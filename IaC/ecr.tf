# ECR repos mirror the public Prefect images.
# After Apply 1, manual `docker push` pushes images here so ECS can pull them.

resource "aws_ecr_repository" "prefect" {
  name                 = "${local.name}/prefect"
  image_tag_mutability = "MUTABLE"
  force_delete         = true # allow terraform destroy without manual cleanup

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_repository" "prefect_aws" {
  name                 = "${local.name}/prefect-aws"
  image_tag_mutability = "MUTABLE"
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "prefect" {
  repository = aws_ecr_repository.prefect.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 5 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 5
      }
      action = { type = "expire" }
    }]
  })
}

resource "aws_ecr_lifecycle_policy" "prefect_aws" {
  repository = aws_ecr_repository.prefect_aws.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep last 5 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 5
      }
      action = { type = "expire" }
    }]
  })
}
