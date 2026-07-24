#!/bin/bash
# watch_job_triggers.sh — run from cron every minute.
# Scans the veloxly data volume for trigger files and launches the corresponding job.
#
# Crontab entry (add with: crontab -e):
#   * * * * * /Users/adamb/WORK/TRADING/ib-gateway-docker/watch_job_triggers.sh >> /Users/adamb/WORK/TRADING/JOB_LOGS/job_trigger_watcher.log 2>&1

TRIGGERS_DIR="/Users/adamb/WORK/TRADING/VELOXLY/veloxly-server/data/triggers"
RUN_JOB="/Users/adamb/WORK/TRADING/ib-gateway-docker/run_job.sh"
CHECK_IMAGE="/Users/adamb/WORK/TRADING/ib-gateway-docker/check_pysys_image.sh"
LOG_DIR="/Users/adamb/WORK/TRADING/JOB_LOGS"

# Hourly image presence check (local-only image can vanish via Docker prune).
# Runs from this every-minute cron so we don't need a separate crontab entry.
if [ -x "$CHECK_IMAGE" ]; then
  minute=$(date +%M)
  if [ "$minute" = "00" ]; then
    "$CHECK_IMAGE" >> "$LOG_DIR/job_check_pysys_image.log" 2>&1 || true
  fi
fi

if [ ! -d "$TRIGGERS_DIR" ]; then
  exit 0
fi

for trigger_file in "$TRIGGERS_DIR"/*; do
  [ -f "$trigger_file" ] || continue
  job_name=$(basename "$trigger_file")
  triggered_at=$(cat "$trigger_file" 2>/dev/null)

  echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) Detected trigger for job: $job_name (requested at $triggered_at)"

  # Remove trigger before launching so a slow job doesn't re-trigger
  rm -f "$trigger_file"

  log_file="$LOG_DIR/job_${job_name}.log"
  echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) Launching: $job_name (log: $log_file)"
  "$RUN_JOB" "$job_name" detached >> "$log_file" 2>&1
done
