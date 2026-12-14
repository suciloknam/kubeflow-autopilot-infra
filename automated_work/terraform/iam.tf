data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "minikube_host" {
  name               = "${var.name}-host-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

# Session Manager shell + port forwarding (replaces SSH and open ports)
resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.minikube_host.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Push/pull only to this project's ECR repos
data "aws_iam_policy_document" "ecr" {
  statement {
    sid       = "EcrAuth"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "EcrProjectRepos"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
    ]
    resources = [for r in aws_ecr_repository.this : r.arn]
  }
}

resource "aws_iam_role_policy" "ecr" {
  name   = "${var.name}-ecr"
  role   = aws_iam_role.minikube_host.id
  policy = data.aws_iam_policy_document.ecr.json
}

# Read ONLY the ArgoCD deploy-key parameter. Uses the AWS-managed aws/ssm KMS
# key, whose key policy already allows decrypt via SSM for this account.
data "aws_caller_identity" "current" {}

resource "aws_iam_role_policy" "deploy_key" {
  name = "${var.name}-read-deploy-key"
  role = aws_iam_role.minikube_host.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["ssm:GetParameter"]
      Resource = "arn:aws:ssm:${var.region}:${data.aws_caller_identity.current.account_id}:parameter${var.deploy_key_param}"
    }]
  })
}

resource "aws_iam_instance_profile" "minikube_host" {
  name = "${var.name}-host-profile"
  role = aws_iam_role.minikube_host.name
}
