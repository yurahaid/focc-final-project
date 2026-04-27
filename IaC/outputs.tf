# Outputs are added incrementally as resources are created.
# See: vpc_id, alb_dns_name, rds_endpoint, ecr_repository_urls below.

output "vpc_id" {
  description = "ID of the main VPC"
  value       = aws_vpc.main.id
}

output "ecr_prefect_url" {
  description = "ECR repository URL for prefect image"
  value       = aws_ecr_repository.prefect.repository_url
}

output "ecr_prefect_aws_url" {
  description = "ECR repository URL for prefect-aws image"
  value       = aws_ecr_repository.prefect_aws.repository_url
}

output "rds_endpoint" {
  description = "RDS instance endpoint (host:port)"
  value       = aws_db_instance.prefect.endpoint
}

output "rds_address" {
  description = "RDS instance hostname"
  value       = aws_db_instance.prefect.address
}

output "alb_dns_name" {
  description = "DNS name of the ALB — use this URL to access Prefect UI"
  value       = "http://${aws_lb.main.dns_name}"
}

output "flow_task_definition_family" {
  description = "ECS task definition family for ephemeral flow runs (configure on the work pool)"
  value       = aws_ecs_task_definition.flow_task.family
}

output "flow_task_definition_arn" {
  description = "Full ARN of the latest flow task definition revision (paste into work pool's Task Definition ARN field)"
  value       = aws_ecs_task_definition.flow_task.arn
}

output "flow_task_role_arn" {
  description = "ARN of the flow task role (paste into work pool's Task Role ARN field)"
  value       = aws_iam_role.flow_task.arn
}

output "ecs_task_execution_role_arn" {
  description = "ARN of the ECS task execution role (paste into work pool's Execution Role ARN field)"
  value       = aws_iam_role.ecs_task_execution.arn
}

output "ecs_cluster_name" {
  description = "ECS cluster name (configure on the work pool)"
  value       = aws_ecs_cluster.main.name
}

output "flow_subnets" {
  description = "Subnets for ephemeral flow tasks (configure on the work pool)"
  value       = [aws_subnet.private[0].id]
}

output "flow_security_group" {
  description = "Security group for ephemeral flow tasks (configure on the work pool)"
  value       = aws_security_group.worker.id
}
