#!/usr/bin/env bash
# One command: destroy everything and verify nothing billable is left.
set -euo pipefail
REGION=ap-south-1
cd "$(dirname "$0")/../terraform"

terraform destroy -auto-approve -input=false

# One-time spot requests close on termination. Listed (not auto-cancelled)
# so this script never touches other spot requests in the account.
echo ">> Open/active spot requests in $REGION (should be empty):"
aws ec2 describe-spot-instance-requests --region $REGION \
  --filters Name=state,Values=open,active \
  --query 'SpotInstanceRequests[].[SpotInstanceRequestId,State,InstanceId]' --output table

echo ">> Checking for unattached EBS volumes..."
aws ec2 describe-volumes --region $REGION --filters Name=status,Values=available \
  --query 'Volumes[].[VolumeId,Size,CreateTime]' --output table

echo ">> Remaining tagged resources (should be empty, may lag a few minutes):"
aws resourcegroupstaggingapi get-resources --region $REGION \
  --tag-filters Key=Project,Values=kubeflow-autopilot \
  --query 'ResourceTagMappingList[].ResourceARN' --output text

echo ">> Down."
