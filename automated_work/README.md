# KubeFlow AutoPilot on AWS — Terraform + Manual + Minikube

## The layering rule

| Layer | What | How | Why this tool |
|---|---|---|---|
| 0 — AWS foundation | VPC, subnet, SG, IAM role, ECR, EC2 host | **Terraform** | Repeatable; `destroy` at night, `apply` in the morning |
| 1 — Cluster bootstrap | `minikube start`, addons, ArgoCD install, ECR pull secret | **Manual (by hand, once)** | Chicken-and-egg: GitOps can't install the thing that does GitOps. Also where you learn the most |
| 2 — Platform | MinIO, Postgres, MLflow, Strimzi/Kafka, kube-prometheus-stack, Argo Workflows, KServe | **Manual Helm first → then ArgoCD apps** | Install by hand to understand values; then commit values to Git so ArgoCD owns them |
| 3 — Your code | drift-operator (kopf), CRDs, WorkflowTemplates, InferenceServices | **Git + ArgoCD only** | This is the "GitOps-driven" feature in the brief |

Rule of thumb: if it lives in AWS → Terraform. If it lives in Kubernetes → Helm/YAML in Git, synced by ArgoCD.
Manual work is allowed only for the first-time learning pass and for the bootstrap.

## Layer 0 — Terraform

```bash
cd terraform
terraform init
terraform plan -out tf.plan
terraform apply tf.plan
terraform output
```

Access: no SSH, no inbound ports. Use SSM:

```bash
aws ssm start-session --target <instance_id> --region ap-south-1
sudo su - ubuntu
cat /var/log/kf-bootstrap.done   # wait for "BOOTSTRAP DONE"
```

## Layer 1 — Manual bootstrap (as user `ubuntu`)

```bash
minikube start --driver=docker --cpus=7 --memory=28g --disk-size=90g \
  --kubernetes-version=stable
minikube addons enable metrics-server
minikube addons enable ingress
kubectl get nodes

# ArgoCD
kubectl create ns argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
```

ECR pull secret (host uses instance role; pods never see the role because IMDS hop limit = 1):

```bash
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
REG=$ACCOUNT.dkr.ecr.ap-south-1.amazonaws.com
kubectl create secret docker-registry ecr-pull --docker-server=$REG \
  --docker-username=AWS --docker-password="$(aws ecr get-login-password)" \
  -n mlops --dry-run=client -o yaml | kubectl apply -f -
# Token lasts 12h → put the above in a cron every 6h on the host.
```

Open a UI from your laptop (two hops: laptop → SSM → host → kubectl port-forward):

```bash
# on host
kubectl -n argocd port-forward svc/argocd-server 8080:443
# on laptop
aws ssm start-session --target <id> --document-name AWS-StartPortForwardingSession \
  --parameters portNumber=8080,localPortNumber=8080
# browse https://localhost:8080
```

## Layer 2 — Platform install order (manual Helm pass, then convert to ArgoCD Applications)

1. MinIO (buckets: raw-data, processed-data, models)
2. PostgreSQL (MLflow backend)
3. MLflow (backend = Postgres, artifacts = MinIO via `MLFLOW_S3_ENDPOINT_URL`)
4. Strimzi operator → Kafka cluster (single broker, KRaft, replicas = 1)
5. kube-prometheus-stack
6. Argo Workflows
7. cert-manager → KServe

KServe decision: **RawDeployment** mode is light (no Knative/Istio) but has no
`canaryTrafficPercent`. **Serverless** mode (Knative + Kourier) gives canary for
Phase 4 but costs ~3–4 GiB more RAM. Start Raw; switch when you reach Phase 4.

## Repo layout to aim for

```
terraform/                # Layer 0
gitops/
  bootstrap/root-app.yaml # app-of-apps, applied manually once
  platform/<component>/   # Helm values per component (Layer 2)
  ml/                     # CRDs, ModelDriftMonitor CRs, WorkflowTemplates, InferenceServices
operator/                 # kopf drift-operator source + Dockerfile
pipelines/                # trainer, eval-gate containers
```

## Cost discipline

- `use_spot = true` (persistent, stop on interruption) — cluster survives on EBS.
- Stop the instance when not working: `aws ec2 stop-instances --instance-ids <id>`;
  Minikube comes back with `minikube start`.
- `terraform destroy` at end of a phase. Everything in Layer 2/3 is rebuilt from Git.

## Phase B (after it works)

- Move state to S3 backend with `use_lockfile = true`.
- Add an EventBridge Scheduler / Lambda to auto-stop the instance at night.
- Replace MinIO with real S3 + IRSA-style access if you later move to EKS.
