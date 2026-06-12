#!/bin/bash
# Run a pysystemtrade job in a Docker container
#
# Uses local disk for data (no gcsfuse). GCS is backup only, synced nightly.
#
# Image: veloxly/pysystemtrade-local-job:latest
# Compose: docker-compose.pysys-local.yml
# Data:    ~/WORK/TRADING/DATA/pysys-data (bind mount → /app/data)
#
# Example usage:
#   ./run_job.sh update_total_capital
#   ./run_job.sh run_stack_handler detached

ROOT_FOLDER="/Users/adamb/WORK/TRADING/ib-gateway-docker/"
JOB_NAME="$1"
MODE="$2"             # Optional: "detached"
COMPOSE_FILE="docker-compose.pysys-local.yml"
SERVICE_NAME="pysystemtrade-local-job"

if [ -z "$JOB_NAME" ]; then
  echo "Usage: $0 <JOB_COMMAND> [detached]"
  exit 1
fi

# Sanitize JOB_NAME for container names (replace invalid chars)
SAFE_JOB_NAME=${JOB_NAME//[^a-zA-Z0-9_]/_}

# Build a unique container name
TIMESTAMP=$(date +%s)
CONTAINER_NAME="job_${SAFE_JOB_NAME}_${TIMESTAMP}"

# Common flags
COMMON_FLAGS=(
  --no-deps
  --name "$CONTAINER_NAME"
  -e JOB_COMMAND="$JOB_NAME"
  -e DO_CONNECTIVITY_CHECK="false"
)

if [ "$MODE" = "detached" ]; then
  echo "Starting job '$JOB_NAME' in detached mode as container '$CONTAINER_NAME'..."
  echo "  Using image: veloxly/pysystemtrade-local-job:latest"
  /usr/local/bin/docker compose -f "$ROOT_FOLDER$COMPOSE_FILE" run -d "${COMMON_FLAGS[@]}" "$SERVICE_NAME"
  echo " -> Container $CONTAINER_NAME started."
else
  echo "Running job '$JOB_NAME' (container: $CONTAINER_NAME) and waiting for completion..."
  echo "  Using image: veloxly/pysystemtrade-local-job:latest"
  /usr/local/bin/docker compose -f "$ROOT_FOLDER$COMPOSE_FILE" run --rm "${COMMON_FLAGS[@]}" "$SERVICE_NAME"
  echo " -> Job $JOB_NAME finished; container $CONTAINER_NAME removed."
fi
