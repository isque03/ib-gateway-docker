#!/bin/bash

# Ensure that the default subnet has Private Google Access enabled
gcloud compute networks subnets update default \
  --region=us-central1 \
  --enable-private-ip-google-access

# Create the firewall rule to allow all egress traffic from the instance
gcloud compute firewall-rules create allow-egress-all \
  --network=default \
  --direction=EGRESS \
  --priority=1000 \
  --action=ALLOW \
  --rules=all \
  --destination-ranges=0.0.0.0/0 || echo "Firewall rule already exists"

# Authenticate Docker with Google Artifact Registry
gcloud auth configure-docker us-east4-docker.pkg.dev


# Read and format environment variables from .env with proper escaping
if [ -f .env ]; then
  ENV_VARS=$(grep -v '^#' .env | \
    sed 's/"/\\"/g' | \
    sed 's/ /\\ /g' | \
    paste -sd, -)
else
  echo ".env file not found!"
  exit 1
fi
echo $ENV_VARS

# Deploy the instance with container
gcloud compute instances create-with-container ib-gateway \
  --project=veloxly \
  --zone=us-central1-c \
  --machine-type=e2-micro \
  --network-interface=network-tier=STANDARD,stack-type=IPV4_ONLY,subnet=default,no-address \
  --no-restart-on-failure \
  --maintenance-policy=TERMINATE \
  --provisioning-model=SPOT \
  --instance-termination-action=STOP \
  --service-account=816885426561-compute@developer.gserviceaccount.com \
  --scopes=https://www.googleapis.com/auth/devstorage.read_only,\
https://www.googleapis.com/auth/logging.write,\
https://www.googleapis.com/auth/monitoring.write,\
https://www.googleapis.com/auth/service.management.readonly,\
https://www.googleapis.com/auth/servicecontrol,\
https://www.googleapis.com/auth/trace.append \
  --image=projects/cos-cloud/global/images/cos-stable-117-18613-0-79 \
  --boot-disk-size=10GB \
  --boot-disk-type=pd-balanced \
  --boot-disk-device-name=ib-gateway \
  --container-image=us-east4-docker.pkg.dev/veloxly/pysystemtrade/ib-gateway:latest \
  --container-restart-policy=always \
  --shielded-secure-boot \
  --shielded-vtpm \
  --shielded-integrity-monitoring \
  --labels=goog-ec-src=vm_add-gcloud,container-vm=cos-stable-117-18613-0-79 \
  --container-env-file .env \
#  --container-env="${ENV_VARS}"

# List the current firewall rules for verification
gcloud compute firewall-rules list --filter="network=default"

