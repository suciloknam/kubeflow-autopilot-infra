data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
}

resource "aws_instance" "minikube_host" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.minikube_host.id]
  iam_instance_profile   = aws_iam_instance_profile.minikube_host.name

  # IMDSv2 only, hop limit 1: containers/pods inside Minikube CANNOT reach
  # the instance role. Only the host itself can (used for ECR token refresh).
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_gb
    encrypted             = true
    delete_on_termination = true
  }

  dynamic "instance_market_options" {
    for_each = var.use_spot ? [1] : []
    content {
      market_type = "spot"
      spot_options {
        spot_instance_type             = "one-time"
        instance_interruption_behavior = "terminate"
      }
    }
  }

  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    region           = var.region
    minikube_cpus    = var.minikube_cpus
    minikube_memory  = var.minikube_memory
    argocd_version   = var.argocd_version
    gitops_repo_url  = var.gitops_repo_url
    deploy_key_param = var.deploy_key_param
  })
  user_data_replace_on_change = false

  tags = { Name = "${var.name}-minikube-host" }

  lifecycle {
    ignore_changes = [ami] # don't rebuild the cluster when a newer AMI appears
  }
}
