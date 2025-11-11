package main

import (
	"encoding/json"
	"fmt"
	"time"
)

// SidekiqJob represents a Sidekiq job payload
type SidekiqJob struct {
	Queue     string        `json:"queue"`
	Class     string        `json:"class"`
	Args      []interface{} `json:"args"`
	Retry     bool          `json:"retry"`
	JID       string        `json:"jid"`
	CreatedAt float64       `json:"created_at"`
	EnqueuedAt float64      `json:"enqueued_at,omitempty"`
}

// generateJID generates a unique job ID (simplified version)
func generateJID() string {
	return fmt.Sprintf("%d", time.Now().UnixNano())
}

// enqueueSidekiqJob pushes a job to Sidekiq via Redis
func enqueueSidekiqJob(queue, class string, args []interface{}) error {
	job := SidekiqJob{
		Queue:     queue,
		Class:     class,
		Args:      args,
		Retry:     true,
		JID:       generateJID(),
		CreatedAt: float64(time.Now().Unix()) + float64(time.Now().Nanosecond())/1e9,
	}

	jobJSON, err := json.Marshal(job)
	if err != nil {
		return fmt.Errorf("failed to marshal job: %w", err)
	}

	// Push to Sidekiq queue in Redis
	queueName := fmt.Sprintf("queue:%s", queue)
	if err := redisClient.LPush(ctx, queueName, string(jobJSON)).Err(); err != nil {
		return fmt.Errorf("failed to push to Redis queue: %w", err)
	}

	return nil
}

// enqueuePersistChatJob enqueues a PersistChatWorker job
func enqueuePersistChatJob(applicationToken string, chatNumber int) error {
	return enqueueSidekiqJob("default", "PersistChatWorker", []interface{}{
		applicationToken,
		chatNumber,
	})
}

// enqueuePersistMessageJob enqueues a PersistMessageWorker job
func enqueuePersistMessageJob(applicationToken string, chatNumber int, messageNumber int) error {
	return enqueueSidekiqJob("default", "PersistMessageWorker", []interface{}{
		applicationToken,
		chatNumber,
		messageNumber,
	})
}
