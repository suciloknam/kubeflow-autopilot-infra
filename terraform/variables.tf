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

# Persistent spot with stop-on-interruption: EBS (and your cluster) survives,
# instance just stops. Big saving for a lab box.
variable "use_spot" {
  type    = bool
  default = true
}

variable "ecr_repositories" {
  type    = list(string)
  default = ["drift-operator", "eval-gate", "trainer", "model-server"]
}
