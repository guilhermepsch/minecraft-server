#!/bin/bash
set -e

echo "Checking for spot termination notice..."

# Function to check for termination notice
check_termination() {
    local response
    response=$(curl -s --max-time 5 --connect-timeout 5 http://169.254.169.254/latest/meta-data/spot/instance-action 2>/dev/null || echo "")
    if [[ "$response" == *"terminate"* ]]; then
        return 0
    fi
    return 1
}

# Function to send warning to players
warn_players() {
    local CONTAINER_ID
    CONTAINER_ID=$(docker ps --filter "ancestor=itzg/minecraft-server" --format "{{.ID}}" | head -1)
    if [ ! -z "$CONTAINER_ID" ]; then
        echo "Sending warning to players..."
        docker exec $CONTAINER_ID rcon-cli "tellraw @a {\"text\":\"? SPOT INSTANCE TERMINATION DETECTED! ?\",\"color\":\"red\",\"bold\":true}" 2>/dev/null || true
        docker exec $CONTAINER_ID rcon-cli "tellraw @a {\"text\":\"Server will shut down in 2 minutes!\",\"color\":\"yellow\"}" 2>/dev/null || true
        docker exec $CONTAINER_ID rcon-cli "tellraw @a {\"text\":\"Please finish what you're doing and log out.\",\"color\":\"yellow\"}" 2>/dev/null || true
    fi
}

# Check for termination notice
if check_termination; then
    echo "Spot termination notice received! Starting graceful shutdown..."
    
    # Send immediate warning to players
    warn_players
    
    # Start graceful shutdown
    /opt/minecraft/graceful-shutdown.sh
    
    echo "Spot termination handler completed."
else
    echo "No termination notice detected."
fi
