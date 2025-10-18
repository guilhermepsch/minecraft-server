#!/bin/bash
set -e

echo "Starting graceful Minecraft shutdown..."

# Create a lock file to prevent multiple shutdowns
LOCK_FILE="/opt/minecraft/shutdown.lock"
if [ -f "$LOCK_FILE" ]; then
    echo "Shutdown already in progress, exiting..."
    exit 0
fi
touch "$LOCK_FILE"

# Cleanup function
cleanup() {
    rm -f "$LOCK_FILE"
}
trap cleanup EXIT

# Function to send RCON command with error handling
send_rcon() {
    local CONTAINER_ID="$1"
    local COMMAND="$2"
    docker exec "$CONTAINER_ID" rcon-cli "$COMMAND" 2>/dev/null || echo "Failed to send RCON command: $COMMAND"
}

# Function to check if container is running
is_container_running() {
    local CONTAINER_ID="$1"
    docker ps --filter "id=$CONTAINER_ID" --format "{{.ID}}" | grep -q "$CONTAINER_ID"
}

# Find the Minecraft container
CONTAINER_ID=$(docker ps --filter "ancestor=itzg/minecraft-server" --format "{{.ID}}" | head -1)

if [ ! -z "$CONTAINER_ID" ] && is_container_running "$CONTAINER_ID"; then
    echo "Found Minecraft container: $CONTAINER_ID"
    
    # Send warning messages to players
    echo "Warning players about server shutdown..."
    send_rcon "$CONTAINER_ID" "tellraw @a {\"text\":\"?? SERVER SHUTDOWN WARNING ??\",\"color\":\"red\",\"bold\":true}"
    send_rcon "$CONTAINER_ID" "tellraw @a {\"text\":\"Server will shut down in 30 seconds!\",\"color\":\"yellow\"}"
    send_rcon "$CONTAINER_ID" "tellraw @a {\"text\":\"Please save your work and log out safely.\",\"color\":\"yellow\"}"
    sleep 5
    
    # Check if container is still running
    if is_container_running "$CONTAINER_ID"; then
        send_rcon "$CONTAINER_ID" "tellraw @a {\"text\":\"?? 25 seconds remaining ??\",\"color\":\"gold\"}"
        sleep 5
    fi
    
    if is_container_running "$CONTAINER_ID"; then
        send_rcon "$CONTAINER_ID" "tellraw @a {\"text\":\"?? 20 seconds remaining ??\",\"color\":\"gold\"}"
        sleep 5
    fi
    
    if is_container_running "$CONTAINER_ID"; then
        send_rcon "$CONTAINER_ID" "tellraw @a {\"text\":\"?? 15 seconds remaining ??\",\"color\":\"orange\"}"
        sleep 5
    fi
    
    if is_container_running "$CONTAINER_ID"; then
        send_rcon "$CONTAINER_ID" "tellraw @a {\"text\":\"?? 10 seconds remaining ??\",\"color\":\"orange\"}"
        sleep 5
    fi
    
    if is_container_running "$CONTAINER_ID"; then
        send_rcon "$CONTAINER_ID" "tellraw @a {\"text\":\"?? 5 seconds remaining ??\",\"color\":\"red\"}"
        sleep 5
    fi
    
    # Send save command
    if is_container_running "$CONTAINER_ID"; then
        echo "Saving world..."
        send_rcon "$CONTAINER_ID" "tellraw @a {\"text\":\"? Saving world...\",\"color\":\"green\"}"
        send_rcon "$CONTAINER_ID" "save-all"
        sleep 3
    fi
    
    # Send stop command
    if is_container_running "$CONTAINER_ID"; then
        echo "Stopping Minecraft server gracefully..."
        send_rcon "$CONTAINER_ID" "tellraw @a {\"text\":\"? Server shutting down now!\",\"color\":\"red\",\"bold\":true}"
        send_rcon "$CONTAINER_ID" "stop"
        
        # Wait for graceful shutdown (max 60 seconds)
        echo "Waiting for graceful shutdown..."
        timeout 60 docker wait "$CONTAINER_ID" || echo "Container shutdown timeout reached"
    fi
    
    echo "Minecraft server stopped gracefully"
else
    echo "No Minecraft container found or container not running"
fi

# Ensure EFS is properly synced
echo "Syncing filesystem..."
sync

echo "Graceful shutdown completed"
