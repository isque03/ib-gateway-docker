#!/bin/bash
# Build and push IB Gateway image to GCP registry
#
# ⚠️  NOTE: This builds IB Gateway, NOT pysystemtrade
#
# This script builds the IB Gateway container and pushes it to GCP.
# For pysystemtrade images, use rebuild-all.sh or build-job.sh instead.
#
# Usage:
#   ./build-gcp.sh
#
# Prerequisites:
#   - gcloud auth configured: gcloud auth configure-docker us-east4-docker.pkg.dev

set -e

echo "Building IB Gateway image..."
echo "  ⚠️  Note: This is for IB Gateway, not pysystemtrade"
echo ""

docker-compose build

echo ""
echo "Tagging and pushing to Google Cloud..."
echo "If permission problems, execute: gcloud auth configure-docker us-east4-docker.pkg.dev"
echo ""

docker push us-east4-docker.pkg.dev/veloxly/pysystemtrade/ib-gateway:latest

echo ""
echo "✓ IB Gateway image pushed to GCP successfully"
echo "  Image: us-east4-docker.pkg.dev/veloxly/pysystemtrade/ib-gateway:latest"
