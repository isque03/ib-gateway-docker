#!/bin/zsh
#
# IB Gateway Health Watchdog Script
#
# This script monitors the IB Gateway Docker container health status and
# restarts it if it has been persistently unhealthy for an extended period.
# This prevents frequent restarts on brief outages while ensuring recovery
# from genuine failures.
#
# Usage: Add to crontab to run every 5 minutes:
#   */5 * * * * /Users/adamb/WORK/TRADING/ib-gateway-docker/check_ib_gateway_health.sh
#

set -euo pipefail

# Configuration
CONTAINER_NAME="algo-trader-ib-gateway-1"  # Adjust if your container name differs
STATE_FILE="/tmp/ib_gateway_unhealthy_count"
LOG_FILE="/Users/adamb/ib-gateway-watchdog.log"
UNHEALTHY_THRESHOLD=3  # Number of consecutive unhealthy checks before restart
RESTART_SCRIPT="/Users/adamb/WORK/TRADING/ib-gateway-docker/restart_ib_gateway.sh"

# Function to log messages
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" | tee -a "$LOG_FILE"
}

# Check if container exists and get health status
STATUS="unknown"
if docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    STATUS=$(docker inspect --format '{{.State.Health.Status}}' "$CONTAINER_NAME" 2>/dev/null || echo "no-healthcheck")
else
    log "WARNING: Container ${CONTAINER_NAME} not found. Is it running?"
    exit 0
fi

# Initialize or read unhealthy count
COUNT=0
if [ -f "$STATE_FILE" ]; then
    COUNT=$(<"$STATE_FILE" 2>/dev/null || echo "0")
    # Ensure COUNT is numeric
    if ! [[ "$COUNT" =~ ^[0-9]+$ ]]; then
        COUNT=0
    fi
fi

# Update unhealthy count based on current status
if [ "$STATUS" = "unhealthy" ]; then
    COUNT=$((COUNT + 1))
    log "Container health status: UNHEALTHY (consecutive failures: ${COUNT}/${UNHEALTHY_THRESHOLD})"
elif [ "$STATUS" = "healthy" ]; then
    if [ "$COUNT" -gt 0 ]; then
        log "Container health status: HEALTHY (recovered after ${COUNT} unhealthy checks)"
    fi
    COUNT=0
elif [ "$STATUS" = "starting" ]; then
    log "Container health status: STARTING (waiting for initial healthcheck period)"
    COUNT=0
elif [ "$STATUS" = "no-healthcheck" ]; then
    log "WARNING: Container has no healthcheck configured. Cannot monitor health."
    COUNT=0
else
    log "Container health status: ${STATUS}"
    # For unknown statuses, don't increment count but don't reset it either
fi

# Save updated count
echo "$COUNT" > "$STATE_FILE"

# Restart container if persistently unhealthy
if [ "$STATUS" = "unhealthy" ] && [ "$COUNT" -ge "$UNHEALTHY_THRESHOLD" ]; then
    log "ALERT: Container has been unhealthy for ${COUNT} consecutive checks. Restarting container..."
    
    if [[ ! -x "$RESTART_SCRIPT" ]]; then
        log "ERROR: canonical restart script is missing or not executable: $RESTART_SCRIPT"
        exit 1
    fi
    "$RESTART_SCRIPT"
    log "Container recreated through the Keychain-backed boot path"
    
    # Reset counter after restart
    echo 0 > "$STATE_FILE"
    log "Restart complete. Monitoring will resume on next check."
fi

exit 0
