#!/bin/bash
# Build script for pysystemtrade job image
#
# SOURCE OF TRUTH: Builds from PYSYS_STAGING/Dockerfile.gcsfuse.job
# 
# This script builds the job image (veloxly/pysystemtrade-gcsfuse-job:latest)
# which extends veloxly/pysystemtrade:latest (built from PYSYS_STAGING/pysystemtrade/)
#
# Consolidation Note (2025-12-03):
# - Base image (veloxly/pysystemtrade:latest) must be built first from PYSYS_STAGING/
# - Job image uses PYSYS_STAGING/Dockerfile.gcsfuse.job via docker-compose
# - For complete rebuild, use rebuild-all.sh instead
#
# Usage:
#   ./build-job.sh
#
# Prerequisites:
#   - veloxly/pysystemtrade:latest must exist (build from PYSYS_STAGING/build.sh first)

set -e

echo "Building pysystemtrade job image..."
echo "  Build context: ../PYSYS_STAGING (source of truth)"
echo "  Dockerfile: PYSYS_STAGING/Dockerfile.gcsfuse.job"
echo "  Base image: veloxly/pysystemtrade:latest (from PYSYS_STAGING/pysystemtrade/)"
echo "  Job image: veloxly/pysystemtrade-gcsfuse-job:latest"
echo "  Network: algo-trader"
echo ""

docker compose -f docker-compose.pysys-gcs.yml build pysystemtrade-job

echo ""
echo "✓ Job image built successfully"
echo "  Image: veloxly/pysystemtrade-gcsfuse-job:latest"
