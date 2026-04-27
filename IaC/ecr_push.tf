# Push public Prefect images into our ECR.
#
# Anti-pattern in production (build/push belongs in CI/CD), but for a
# homework project it removes the manual step between `terraform apply`
# and the ECS services becoming healthy.
#
# Requirements on the host running `terraform apply`:
#   - Docker daemon running
#   - AWS CLI v2 with credentials matching the provider
#   - Outbound 443 to Docker Hub and ECR
#
# Trigger semantics: re-runs only when the tag string changes. If the
# image is deleted from ECR manually, run `terraform taint
# null_resource.push_prefect_image` to force a re-push.

locals {
  ecr_login_cmd = "aws ecr get-login-password --region ${var.region} | docker login --username AWS --password-stdin ${local.account_id}.dkr.ecr.${var.region}.amazonaws.com"
}

resource "null_resource" "push_prefect_image" {
  triggers = {
    image_tag = var.prefect_image_tag
    repo_url  = aws_ecr_repository.prefect.repository_url
  }

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    command     = <<-EOT
      set -euo pipefail
      ${local.ecr_login_cmd}
      docker pull --platform linux/amd64 prefecthq/prefect:${var.prefect_image_tag}
      docker tag prefecthq/prefect:${var.prefect_image_tag} ${aws_ecr_repository.prefect.repository_url}:${var.prefect_image_tag}
      docker push ${aws_ecr_repository.prefect.repository_url}:${var.prefect_image_tag}
    EOT
  }

  depends_on = [aws_ecr_repository.prefect]
}

resource "null_resource" "push_prefect_aws_image" {
  triggers = {
    image_tag = var.prefect_aws_image_tag
    repo_url  = aws_ecr_repository.prefect_aws.repository_url
  }

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    command     = <<-EOT
      set -euo pipefail
      ${local.ecr_login_cmd}
      docker pull --platform linux/amd64 prefecthq/prefect-aws:${var.prefect_aws_image_tag}
      docker tag prefecthq/prefect-aws:${var.prefect_aws_image_tag} ${aws_ecr_repository.prefect_aws.repository_url}:${var.prefect_aws_image_tag}
      docker push ${aws_ecr_repository.prefect_aws.repository_url}:${var.prefect_aws_image_tag}
    EOT
  }

  depends_on = [aws_ecr_repository.prefect_aws]
}
