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

resource "aws_iam_instance_profile" "minikube_host" {
  name = "${var.name}-host-profile"
  role = aws_iam_role.minikube_host.name
}
