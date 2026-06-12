#!/usr/bin/env bash
#
# sync_gcs_bucket.sh
#
# Syncs between a local folder and a GCS bucket using gcloud storage rsync.
# Usage: ./sync_gcs_bucket.sh [-n] [-k] SRC DST [LOG_FILE]
#   -n          Dry-run (show what would change, don't copy/delete)
#   -k          No-delete: copy new/changed files only, never delete at destination.
#               Use -k when pushing local→GCS as a backup (additive only).
#               Without -k, destination is a strict mirror of source.
#   SRC/DST     Either a local path or gs://bucket/path
#   LOG_FILE    optional path to append stdout/stderr (defaults to stdout)
#
# Requirements:
#   • Google Cloud SDK installed (gcloud)
#   • Authenticated (service account key or gcloud auth login)
#

set -euo pipefail

# Cron-safe PATH
export PATH="/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"
export HOME="${HOME:-/Users/adamb}"

# --- explicit cron-safe GCP identity ----------
GCP_PROJECT="${GCP_PROJECT:-veloxly}"
GOOGLE_APPLICATION_CREDENTIALS="${GOOGLE_APPLICATION_CREDENTIALS:-/Users/adamb/.gcp/veloxly-8737756f2f3c.json}"
export GOOGLE_APPLICATION_CREDENTIALS
export CLOUDSDK_CONFIG="${CLOUDSDK_CONFIG:-${HOME}/.config/gcloud-sync-gcs-bucket}"
export CLOUDSDK_CORE_PROJECT="$GCP_PROJECT"
# ------------------------------------------------

DRYRUN=0
NO_DELETE=0
LOG_DEST="/dev/stdout"

while getopts ":nk" opt; do
  case $opt in
    n) DRYRUN=1 ;;
    k) NO_DELETE=1 ;;
    \?) echo "Invalid option: -$OPTARG" >&2; exit 1 ;;
  esac
done
shift $((OPTIND-1))

if [ $# -lt 2 ] || [ $# -gt 3 ]; then
  echo "Usage: $0 [-n] [-k] SRC DST [LOG_FILE]" >&2
  exit 1
fi

SRC="$1"
DST="$2"
[ $# -eq 3 ] && LOG_DEST="$3"

command -v gcloud >/dev/null 2>&1 || { echo "Need gcloud in PATH"; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "Need python3 in PATH"; exit 1; }

if [ ! -f "$GOOGLE_APPLICATION_CREDENTIALS" ]; then
  echo "Service account key not found: $GOOGLE_APPLICATION_CREDENTIALS" >&2
  exit 1
fi

mkdir -p "$CLOUDSDK_CONFIG"

SERVICE_ACCOUNT_EMAIL="$(
  python3 - <<'PY' "$GOOGLE_APPLICATION_CREDENTIALS"
import json, sys
with open(sys.argv[1], "r", encoding="utf-8") as fh:
    print(json.load(fh)["client_email"])
PY
)"

ACTIVE_ACCOUNT="$(gcloud auth list --filter='status:ACTIVE' --format='value(account)' 2>/dev/null || true)"
if [ "$ACTIVE_ACCOUNT" != "$SERVICE_ACCOUNT_EMAIL" ]; then
  gcloud auth activate-service-account "$SERVICE_ACCOUNT_EMAIL" \
    --key-file="$GOOGLE_APPLICATION_CREDENTIALS" \
    --project="$GCP_PROJECT" \
    --quiet >/dev/null
fi

gcloud config set project "$GCP_PROJECT" --quiet >/dev/null
CONFIG_PROJECT="$(gcloud config get-value project 2>/dev/null || true)"
ACTIVE_ACCOUNT="$(gcloud auth list --filter='status:ACTIVE' --format='value(account)' 2>/dev/null || true)"

# Create local dir if destination is local
[[ "$DST" != gs://* ]] && mkdir -p "$DST"

# Build rsync args
RSYNC_ARGS=( -r --exclude=".*\.pck$" )
[ "$NO_DELETE" -eq 0 ] && RSYNC_ARGS+=( --delete-unmatched-destination-objects )
[ "$DRYRUN"    -eq 1 ] && RSYNC_ARGS+=( --dry-run )

{
  echo "[$(date +'%Y-%m-%dT%H:%M:%S%z')] Starting gcloud storage rsync"
  echo "  Cloud SDK config dir: $CLOUDSDK_CONFIG"
  echo "  Active acct:          $ACTIVE_ACCOUNT"
  echo "  Active proj:          $CONFIG_PROJECT"
  echo "  No-delete:            $NO_DELETE"
  echo "  Command:   gcloud storage rsync ${RSYNC_ARGS[*]} $SRC $DST"
  echo
  gcloud storage rsync "${RSYNC_ARGS[@]}" "$SRC" "$DST"
  echo
  echo "[$(date +'%Y-%m-%dT%H:%M:%S%z')] Completed"
} >> "$LOG_DEST" 2>&1
