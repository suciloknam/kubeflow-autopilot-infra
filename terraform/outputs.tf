output "instance_id" {
  value = aws_instance.minikube_host.id
}

output "ssm_shell" {
  value = "aws ssm start-session --target ${aws_instance.minikube_host.id} --region ${var.region}"
}

# Example: forward ArgoCD UI. On the host first run:
#   kubectl -n argocd port-forward svc/argocd-server 8080:443
output "ssm_port_forward_example" {
  value = "aws ssm start-session --target ${aws_instance.minikube_host.id} --region ${var.region} --document-name AWS-StartPortForwardingSession --parameters portNumber=8080,localPortNumber=8080"
}

output "ecr_repository_urls" {
  value = { for k, r in aws_ecr_repository.this : k => r.repository_url }
}
