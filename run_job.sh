#!/bin/bash
# Run a pysystemtrade job in a Docker container
#
# Uses local disk for data (no gcsfuse). GCS is backup only, synced nightly.
#
# Image: veloxly/pysystemtrade:latest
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
REQUIRED_IMAGE="veloxly/pysystemtrade:latest"

update_roll_alert() {
  case "$JOB_NAME" in
    auto_check_roll_status|run_auto_roll_expired) ;;
    *) return 0 ;;
  esac

  local exit_code="$1"
  local log_dir="${ROOT_FOLDER%/}/../JOB_LOGS"
  local alert="$log_dir/ALERT_${JOB_NAME}"
  if [ "$exit_code" -eq 0 ]; then
    if [ -f "$alert" ]; then
      rm -f "$alert"
    fi
    return
  fi

  local message="$(date -u +%Y-%m-%dT%H:%M:%SZ) $JOB_NAME failed (exit $exit_code). See $log_dir/job_${JOB_NAME}.log"
  printf '%s\n' "$message" > "$alert"
  /usr/bin/logger -p user.err -t veloxly-roll "$message"
}

if [ -z "$JOB_NAME" ]; then
  echo "Usage: $0 <JOB_COMMAND> [detached]"
  exit 1
fi

# Preflight: local image must exist. Compose pull_policy=never will also fail,
# but this gives an actionable rebuild hint instead of a cryptic pull error.
if ! /usr/local/bin/docker image inspect "$REQUIRED_IMAGE" >/dev/null 2>&1; then
  echo " -> ERROR: Required Docker image missing: $REQUIRED_IMAGE" >&2
  echo "    Cron jobs cannot update prices/rolls until this image is restored." >&2
  echo "    Rebuild with:" >&2
  echo "      cd /Users/adamb/WORK/TRADING/ib-gateway-docker && ./rebuild-all.sh --no-push" >&2
  echo "    Or locally:" >&2
  echo "      cd /Users/adamb/WORK/TRADING/PYSYS_STAGING && ./build.sh" >&2
  update_roll_alert 127
  exit 127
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
  echo "  Using image: $REQUIRED_IMAGE"
  /usr/local/bin/docker compose -f "$ROOT_FOLDER$COMPOSE_FILE" run -d "${COMMON_FLAGS[@]}" "$SERVICE_NAME"
  echo " -> Container $CONTAINER_NAME started."
else
  echo "Running job '$JOB_NAME' (container: $CONTAINER_NAME) and waiting for completion..."
  echo "  Using image: $REQUIRED_IMAGE"
  /usr/local/bin/docker compose -f "$ROOT_FOLDER$COMPOSE_FILE" run --rm "${COMMON_FLAGS[@]}" "$SERVICE_NAME"
  EXIT_CODE=$?
  update_roll_alert "$EXIT_CODE"
  if [ $EXIT_CODE -eq 0 ]; then
    echo " -> Job $JOB_NAME finished OK; container $CONTAINER_NAME removed."
  else
    echo " -> ERROR: Job $JOB_NAME exited with code $EXIT_CODE; container $CONTAINER_NAME removed."
    exit $EXIT_CODE
  fi
fi
