#!/bin/bash
# Script to mount GCS buckets and start socat for IB Gateway port translation
set -e

# Map ib-gateway.us-central1-c.c.veloxly.internal to 127.0.0.1 in /etc/hosts
# This ensures connections to the hostname go to localhost, where socat is listening
#cp /etc/hosts /tmp/etchosts && grep -v 'ib-gateway.us-central1-c.c.veloxly.internal' /tmp/etchosts > /tmp/etchosts2 && cat /tmp/etchosts2 > /etc/hosts
#echo "127.0.0.1 ib-gateway.us-central1-c.c.veloxly.internal" >> /etc/hosts

# Start socat in the background to forward 4004 on all interfaces -> algo-trader-ib-gateway-1:4002
# Add -d -d for increased verbosity and log to /tmp/socat.log
#socat -d -d TCP-LISTEN:4004,bind=0.0.0.0,reuseaddr,fork TCP:algo-trader-ib-gateway-1:4002 &> /tmp/socat.log &

# Create mount points if they don't exist
mkdir -p /app/data /pysystemtrade/private /app/reports

# Mount GCS buckets
if [ -f /key.json ]; then
  gcsfuse --key-file /key.json pysys-data /app/data
  gcsfuse --key-file /key.json pysys-private /pysystemtrade/private
  gcsfuse --key-file /key.json pysys-reports /app/reports
else
  echo "GCP key file /key.json not found!"
  exit 1
fi

# Drop into a shell
exec bash
