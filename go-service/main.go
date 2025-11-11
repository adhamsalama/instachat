package main

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"regexp"
	"strconv"
	"time"

	_ "github.com/go-sql-driver/mysql"
	"github.com/redis/go-redis/v9"
)

var (
	db          *sql.DB
	redisClient *redis.Client
	ctx         = context.Background()
)

// Regular expressions for route matching
var (
	createChatRoute    = regexp.MustCompile(`^/applications/([^/]+)/chats$`)
	createMessageRoute = regexp.MustCompile(`^/applications/([^/]+)/chats/(\d+)/messages$`)
)

type ErrorResponse struct {
	Error string `json:"error"`
}

type ChatResponse struct {
	Number        int `json:"number"`
	MessagesCount int `json:"messages_count"`
}

type MessageResponse struct {
	Number     int    `json:"number"`
	ChatNumber int    `json:"chat_number"`
	Body       string `json:"body"`
}

type MessageRequest struct {
	Body string `json:"body"`
}

func main() {
	if err := initDB(); err != nil {
		log.Fatalf("Failed to initialize database: %v", err)
	}
	defer db.Close()

	if err := initRedis(); err != nil {
		log.Fatalf("Failed to initialize Redis: %v", err)
	}
	defer redisClient.Close()

	http.HandleFunc("/", routeHandler)

	port := getEnv("PORT", "8080")
	log.Printf("Go service starting on port %s", port)
	if err := http.ListenAndServe(":"+port, nil); err != nil {
		log.Fatalf("Server failed to start: %v", err)
	}
}

func routeHandler(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")

	if r.Method == http.MethodPost {
		// POST /applications/:token/chats
		if matches := createChatRoute.FindStringSubmatch(r.URL.Path); matches != nil {
			handleCreateChat(w, r, matches[1])
			return
		}

		// POST /applications/:token/chats/:number/messages
		if matches := createMessageRoute.FindStringSubmatch(r.URL.Path); matches != nil {
			chatNumber, _ := strconv.Atoi(matches[2])
			handleCreateMessage(w, r, matches[1], chatNumber)
			return
		}
	}

	if r.Method == http.MethodGet && r.URL.Path == "/health" {
		w.WriteHeader(http.StatusOK)
		json.NewEncoder(w).Encode(map[string]string{"status": "ok"})
		return
	}

	w.WriteHeader(http.StatusNotFound)
	json.NewEncoder(w).Encode(ErrorResponse{Error: "Not found"})
}

func handleCreateChat(w http.ResponseWriter, r *http.Request, appToken string) {
	var appID int64
	err := db.QueryRow("SELECT id FROM applications WHERE token = ?", appToken).Scan(&appID)
	if err == sql.ErrNoRows {
		w.WriteHeader(http.StatusNotFound)
		json.NewEncoder(w).Encode(ErrorResponse{Error: "Application not found"})
		return
	} else if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(ErrorResponse{Error: "Database error"})
		log.Printf("Database error: %v", err)
		return
	}

	// Use Redis INCR to generate sequential chat number atomically
	redisCounterKey := fmt.Sprintf("application:%s:chat_counter", appToken)
	chatNumber, err := redisClient.Incr(ctx, redisCounterKey).Result()
	if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(ErrorResponse{Error: "Redis error"})
		log.Printf("Redis error: %v", err)
		return
	}

	// Store chat data in Redis temporarily
	redisKey := fmt.Sprintf("chat:%s:%d", appToken, chatNumber)
	err = redisClient.HSet(ctx, redisKey, "messages_count", 0).Err()
	if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(ErrorResponse{Error: "Redis error"})
		log.Printf("Redis error: %v", err)
		return
	}

	// Set expiry (1 hour)
	redisClient.Expire(ctx, redisKey, time.Hour)

	// Queue background job to persist to MySQL
	if err := enqueuePersistChatJob(appToken, int(chatNumber)); err != nil {
		log.Printf("Failed to enqueue persist chat job: %v", err)
		// Don't fail the request - job will be retried
	}

	// Return immediate response
	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(ChatResponse{
		Number:        int(chatNumber),
		MessagesCount: 0,
	})
}

func handleCreateMessage(w http.ResponseWriter, r *http.Request, appToken string, chatNumber int) {
	// Parse request body
	var req MessageRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		w.WriteHeader(http.StatusBadRequest)
		json.NewEncoder(w).Encode(ErrorResponse{Error: "Invalid request body"})
		return
	}

	if req.Body == "" {
		w.WriteHeader(http.StatusBadRequest)
		json.NewEncoder(w).Encode(ErrorResponse{Error: "Message body is required"})
		return
	}

	// Validate chat exists (check both MySQL and Redis)
	var chatID int64
	err := db.QueryRow("SELECT id FROM chats WHERE application_token = ? AND number = ?", appToken, chatNumber).Scan(&chatID)
	if err == sql.ErrNoRows {
		// Check if chat exists in Redis (not yet persisted)
		redisKey := fmt.Sprintf("chat:%s:%d", appToken, chatNumber)
		exists, redisErr := redisClient.Exists(ctx, redisKey).Result()
		if redisErr != nil || exists == 0 {
			w.WriteHeader(http.StatusNotFound)
			json.NewEncoder(w).Encode(ErrorResponse{Error: "Chat not found"})
			return
		}
	} else if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(ErrorResponse{Error: "Database error"})
		log.Printf("Database error: %v", err)
		return
	}

	// Use Redis INCR to generate sequential message number atomically
	redisCounterKey := fmt.Sprintf("chat:%s:%d:message_counter", appToken, chatNumber)
	messageNumber, err := redisClient.Incr(ctx, redisCounterKey).Result()
	if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(ErrorResponse{Error: "Redis error"})
		log.Printf("Redis error: %v", err)
		return
	}

	// Store message data in Redis temporarily
	redisKey := fmt.Sprintf("message:%s:%d:%d", appToken, chatNumber, messageNumber)
	err = redisClient.HSet(ctx, redisKey, "body", req.Body).Err()
	if err != nil {
		w.WriteHeader(http.StatusInternalServerError)
		json.NewEncoder(w).Encode(ErrorResponse{Error: "Redis error"})
		log.Printf("Redis error: %v", err)
		return
	}

	redisClient.Expire(ctx, redisKey, time.Hour)

	// Queue background job to persist to MySQL
	if err := enqueuePersistMessageJob(appToken, chatNumber, int(messageNumber)); err != nil {
		log.Printf("Failed to enqueue persist message job: %v", err)
		// Don't fail the request - job will be retried
	}

	w.WriteHeader(http.StatusCreated)
	json.NewEncoder(w).Encode(MessageResponse{
		Number:     int(messageNumber),
		ChatNumber: chatNumber,
		Body:       req.Body,
	})
}

func initDB() error {
	dsn := fmt.Sprintf("%s:%s@tcp(%s)/%s?parseTime=true",
		getEnv("DATABASE_USER", "root"),
		getEnv("DATABASE_PASSWORD", ""),
		getEnv("DATABASE_HOST", "localhost:3306"),
		getEnv("DATABASE_NAME", "instachat_development"),
	)

	var err error
	db, err = sql.Open("mysql", dsn)
	if err != nil {
		return err
	}

	if err = db.Ping(); err != nil {
		return err
	}

	db.SetMaxOpenConns(25)
	db.SetMaxIdleConns(5)
	db.SetConnMaxLifetime(5 * time.Minute)

	log.Println("Database connection established")
	return nil
}

func initRedis() error {
	redisURL := getEnv("REDIS_URL", "redis://localhost:6379/0")

	opt, err := redis.ParseURL(redisURL)
	if err != nil {
		return err
	}

	redisClient = redis.NewClient(opt)

	if err := redisClient.Ping(ctx).Err(); err != nil {
		return err
	}

	log.Println("Redis connection established")
	return nil
}

func getEnv(key, defaultValue string) string {
	if value := os.Getenv(key); value != "" {
		return value
	}
	return defaultValue
}
