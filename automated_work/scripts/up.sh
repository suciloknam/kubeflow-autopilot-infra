#!/usr/bin/env bash
# One command: AWS infra -> Minikube -> ArgoCD -> Git. Run from repo root.
set -euo pipefail
REGION=ap-south-1
cd "$(dirname "$0")/../terraform"

terraform init -input=false
terraform apply -auto-approve -input=false

ID=$(terraform output -raw instance_id)
echo ">> Instance: $ID"

echo ">> Waiting for SSM agent to come online..."
until [ "$(aws ssm describe-instance-information --region $REGION \
  --filters Key=InstanceIds,Values=$ID \
  --query 'InstanceInformationList[0].PingStatus' --output text 2>/dev/null)" = "Online" ]; do
  sleep 15
done

echo ">> Waiting for bootstrap (tools + Minikube + ArgoCD, ~12-15 min)..."
START=$(date +%s)
while true; do
  CMD=$(aws ssm send-command --region $REGION --instance-ids "$ID" \
    --document-name AWS-RunShellScript \
    --parameters 'commands=["test -f /var/log/kf-bootstrap.done && cat /var/log/kf-bootstrap.done || (tail -n 3 /var/log/kf-bootstrap.log; exit 1)"]' \
    --query Command.CommandId --output text)
  sleep 5
  aws ssm wait command-executed --region $REGION --command-id "$CMD" --instance-id "$ID" 2>/dev/null && {
    aws ssm get-command-invocation --region $REGION --command-id "$CMD" --instance-id "$ID" \
      --query StandardOutputContent --output text
    break
  }
  ELAPSED=$(( $(date +%s) - START ))
  if [ "$ELAPSED" -gt 1800 ]; then
    echo "!! Bootstrap not done after 30 min. Check: sudo tail -100 /var/log/kf-bootstrap.log"
    exit 1
  fi
  echo "   still running (${ELAPSED}s)..."
  sleep 45
done

cat <<EOF

>> READY.
   Shell:    aws ssm start-session --region $REGION --target $ID
             sudo su - ubuntu
   Check:    kubectl get nodes; kubectl -n argocd get applications
   Password: kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
EOF
