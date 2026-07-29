#!/usr/bin/env bash
# Weekly cold restart. Re-run the canonical boot path so credentials and
# configuration are resolved again instead of reusing a container's frozen env.
set -euo pipefail

export PATH="/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
BOOT_SCRIPT="/Users/adamb/WORK/TRADING/VELOXLY/veloxly-server/scripts/boot-ib-gateway.sh"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

log "Restarting IB Gateway through Keychain-backed boot path..."
if [[ ! -x "$BOOT_SCRIPT" ]]; then
    log "ERROR: boot script is missing or not executable: $BOOT_SCRIPT"
    exit 1
fi

"$BOOT_SCRIPT" --force-recreate
log "SUCCESS: IB Gateway configuration and credentials reloaded"
