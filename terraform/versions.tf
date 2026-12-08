terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Start with local state. Move to S3 (with use_lockfile = true) once the
  # stack is stable — see README "Phase B".
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project   = "kubeflow-autopilot"
      ManagedBy = "terraform"
      Owner     = var.owner
    }
  }
}
