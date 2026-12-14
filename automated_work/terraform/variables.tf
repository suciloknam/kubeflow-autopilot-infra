variable "region" {
  type    = string
  default = "ap-south-1"
}

variable "owner" {
  type    = string
  default = "suvodip"
}

variable "name" {
  type    = string
  default = "kf-autopilot"
}

variable "vpc_cidr" {
  type    = string
  default = "10.50.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.50.1.0/24"
}

# Kafka + MLflow + Postgres + MinIO + Prometheus/Grafana + ArgoCD + Argo Workflows
# + KServe all on one Minikube node needs ~8 vCPU / 32 GiB. Smaller instances
# work for Phase 1 only.
variable "instance_type" {
  type    = string
  default = "m6a.2xlarge"
}

variable "root_volume_gb" {
  type    = number
  default = 120
}

# Spot, one-time, terminate on interruption. The whole box is rebuilt from
# Terraform + Git in ~15 min, so there is nothing on it worth persisting.
# (One-time also avoids persistent requests re-launching after destroy.)
variable "use_spot" {
  type    = bool
  default = true
}

variable "minikube_cpus" {
  type    = number
  default = 7 # leave 1 vCPU for the host OS, Docker and SSM agent
}

variable "minikube_memory" {
  type    = string
  default = "28g" # leave ~3-4 GiB for the host
}

# Pin a release tag (e.g. "v3.x.y") once you have a known-good version.
variable "argocd_version" {
  type    = string
  default = "stable"
}

# SSH URL of your GitOps repo. Leave "" to skip repo + root app bootstrap.
variable "gitops_repo_url" {
  type    = string
  default = ""
}

# SecureString holding ArgoCD's READ-ONLY deploy key (created once, by hand).
variable "deploy_key_param" {
  type    = string
  default = "/kf-autopilot/argocd-deploy-key"
}

variable "ecr_repositories" {
  type    = list(string)
  default = ["drift-operator", "eval-gate", "trainer", "model-server"]
}
