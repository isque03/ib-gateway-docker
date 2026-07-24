#!/bin/bash
# check_pysys_image.sh — verify the local pysystemtrade job image still exists.
#
# Cron jobs use an ephemeral container (--rm) against a local-only image
# (veloxly/pysystemtrade:latest). If Docker Desktop prune / cleanup removes
# that unused image, every price/roll/systems job fails until it is rebuilt.
#
# Suggested crontab (hourly, weekdays):
#   0 * * * 1-5 /Users/adamb/WORK/TRADING/ib-gateway-docker/check_pysys_image.sh >> /Users/adamb/WORK/TRADING/JOB_LOGS/job_check_pysys_image.log 2>&1

REQUIRED_IMAGE="veloxly/pysystemtrade:latest"
LOG_DIR="/Users/adamb/WORK/TRADING/JOB_LOGS"
ALERT_FLAG="$LOG_DIR/ALERT_MISSING_PYSYS_IMAGE"
TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)

if /usr/local/bin/docker image inspect "$REQUIRED_IMAGE" >/dev/null 2>&1; then
  # Clear sticky alert once restored
  if [ -f "$ALERT_FLAG" ]; then
    echo "$TS OK: $REQUIRED_IMAGE present again; clearing alert flag."
    rm -f "$ALERT_FLAG"
  else
    echo "$TS OK: $REQUIRED_IMAGE present."
  fi
  exit 0
fi

MSG="$TS CRITICAL: Docker image missing: $REQUIRED_IMAGE — cron data updates are broken. Rebuild: cd /Users/adamb/WORK/TRADING/ib-gateway-docker && ./rebuild-all.sh --no-push"
echo "$MSG" >&2
echo "$MSG" > "$ALERT_FLAG"

# Also surface via macOS notification when available (interactive sessions / launchd)
if command -v osascript >/dev/null 2>&1; then
  osascript -e 'display notification "veloxly/pysystemtrade:latest missing — price updates stopped" with title "Veloxly data pipeline"' 2>/dev/null || true
fi

exit 1
