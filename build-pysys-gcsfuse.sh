#!/bin/bash
# Build script for alternative pysystemtrade-gcsfuse image
#
# ⚠️  NOTE: This builds a DIFFERENT image than build-job.sh
# 
# - build-job.sh → veloxly/pysystemtrade-gcsfuse-job:latest (for automated jobs)
# - This script → pysystemtrade-gcsfuse (alternative variant)
#
# SOURCE OF TRUTH: Extends veloxly/pysystemtrade:latest (built from PYSYS_STAGING/pysystemtrade/)
#
# Consolidation Note (2025-12-03):
# - Base image (veloxly/pysystemtrade:latest) must be built first from PYSYS_STAGING/
# - This is an alternative image variant, not the standard job image
# - For standard job image, use build-job.sh or rebuild-all.sh
#
# Usage:
#   ./build-pysys-gcsfuse.sh
#
# Prerequisites:
#   - veloxly/pysystemtrade:latest must exist (build from PYSYS_STAGING/build.sh first)

set -e

echo "Building alternative pysystemtrade-gcsfuse image..."
echo "  Base image: veloxly/pysystemtrade:latest (from PYSYS_STAGING/pysystemtrade/)"
echo "  Output image: pysystemtrade-gcsfuse"
echo "  ⚠️  Note: This is different from the standard job image"
echo ""

docker build -f Dockerfile.pysys -t pysystemtrade-gcsfuse .

echo ""
echo "✓ Alternative image built successfully"
echo "  Image: pysystemtrade-gcsfuse"
