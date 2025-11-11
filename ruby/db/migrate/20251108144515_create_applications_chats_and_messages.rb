class CreateApplicationsChatsAndMessages < ActiveRecord::Migration[7.2]
  def change
    # Applications table
    create_table :applications do |t|
      t.string :name, null: false
      t.string :token, null: false
      t.integer :chats_count, null: false, default: 0

      t.timestamps
    end
    add_index :applications, :token, unique: true

    # Chats table
    create_table :chats do |t|
      t.integer :number, null: false
      t.string :application_token, null: false
      t.integer :messages_count, null: false, default: 0

      t.timestamps
    end
    add_index :chats, [ :application_token, :number ], unique: true

    # Messages table
    create_table :messages do |t|
      t.integer :number, null: false
      t.text :body, null: false
      t.string :application_token, null: false
      t.integer :chat_number, null: false

      t.timestamps
    end
    add_index :messages, [ :application_token, :chat_number, :number ], unique: true
  end
end
