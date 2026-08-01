#!/bin/bash
#
# rebuild-all.sh - Rebuild both base and job Docker images
#
# ⭐ RECOMMENDED SCRIPT for rebuilding pysystemtrade containers
#
# This script rebuilds the complete container stack:
#   1. Base image (veloxly/pysystemtrade:latest) from PYSYS_STAGING/pysystemtrade/
#   2. Job image (veloxly/pysystemtrade-gcsfuse-job:latest) from ib-gateway-docker
#
# SOURCE OF TRUTH: PYSYS_STAGING/pysystemtrade/ is the official source
#
# Consolidation Note (2025-12-03):
# - Base image builds from PYSYS_STAGING/pysystemtrade/ (source of truth)
# - Job image extends base and uses PYSYS_STAGING/Dockerfile.gcsfuse.job
# - Both folders are synced with origin/master (isque03 fork)
#
# Usage:
#   ./rebuild-all.sh [--push]
#
# Options:
#   --push        Also push the base image to the GCP registry (opt-in)
#
# Examples:
#   ./rebuild-all.sh              # Build images locally only
#   ./rebuild-all.sh --push       # Build and push the base image to GCP
#
# Exit codes:
#   0  - Success
#   1  - Base image build failed
#   2  - Job image build failed
#   3  - Invalid arguments
#

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Script directory (ib-gateway-docker)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PYSYS_STAGING_DIR="${SCRIPT_DIR}/../PYSYS_STAGING"

# Check if PYSYS_STAGING exists
if [ ! -d "$PYSYS_STAGING_DIR" ]; then
    echo -e "${RED}Error: PYSYS_STAGING directory not found at: $PYSYS_STAGING_DIR${NC}" >&2
    exit 1
fi

# Parse arguments. Local builds are the default; remote publishing must be
# requested explicitly so routine recovery cannot repopulate Artifact Registry.
PUSH_TO_GCP=false
if [ "${1:-}" == "--push" ]; then
    PUSH_TO_GCP=true
elif [ -n "${1:-}" ]; then
    echo -e "${RED}Error: Unknown argument: $1${NC}" >&2
    echo "Usage: $0 [--push]"
    exit 3
fi

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}  Rebuilding Container Images${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# ============================================================================
# Step 1: Rebuild Base Image
# ============================================================================
echo -e "${YELLOW}[1/2] Rebuilding base image (veloxly/pysystemtrade:latest)...${NC}"
echo -e "${BLUE}       Location: $PYSYS_STAGING_DIR${NC}"
echo ""

cd "$PYSYS_STAGING_DIR"

if [ "$PUSH_TO_GCP" = true ]; then
    echo -e "${BLUE}       Using: build-gcp.sh (will push to GCP registry)${NC}"
    if ! ./build-gcp.sh; then
        echo -e "${RED}Error: Base image build failed${NC}" >&2
        exit 1
    fi
else
    echo -e "${BLUE}       Using: build.sh (local build only)${NC}"
    if ! ./build.sh; then
        echo -e "${RED}Error: Base image build failed${NC}" >&2
        exit 1
    fi
fi

echo ""
echo -e "${GREEN}✓ Base image rebuilt successfully${NC}"
echo ""

# ============================================================================
# Step 2: Rebuild Job Image
# ============================================================================
echo -e "${YELLOW}[2/2] Rebuilding job image (veloxly/pysystemtrade-gcsfuse-job:latest)...${NC}"
echo -e "${BLUE}       Location: $SCRIPT_DIR${NC}"
echo ""

cd "$SCRIPT_DIR"

if ! ./build-job.sh; then
    echo -e "${RED}Error: Job image build failed${NC}" >&2
    exit 2
fi

echo ""
echo -e "${GREEN}✓ Job image rebuilt successfully${NC}"
echo ""

# ============================================================================
# Summary
# ============================================================================
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}  Rebuild Complete!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo "Built images:"
echo "  • veloxly/pysystemtrade:latest (base)"
echo "  • veloxly/pysystemtrade-gcsfuse-job:latest (job)"
echo ""
echo "Next steps:"
echo "  • Run a job: ./run_job.sh <job_name>"
echo "  • View available jobs: ls ../PYSYS_STAGING/pysystemtrade/sysproduction/linux/scripts/"
echo ""
