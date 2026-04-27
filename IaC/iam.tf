# ECS Task Execution Role: used BY ECS service (not by container) to pull images,
# write logs, fetch secrets. Shared by all task definitions.

data "aws_iam_policy_document" "ecs_tasks_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ecs_task_execution" {
  name               = "${local.name}-ecs-task-execution-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution_managed" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Additional policy: allow reading our specific secrets (added after rds.tf creates them)
resource "aws_iam_role_policy" "ecs_task_execution_secrets" {
  name = "${local.name}-ecs-task-execution-secrets"
  role = aws_iam_role.ecs_task_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue"
      ]
      Resource = [
        # Wildcard scoped to our project's secrets — narrowed by Secret naming convention.
        "arn:aws:secretsmanager:${var.region}:${local.account_id}:secret:${local.name}/*"
      ]
    }]
  })
}

# Prefect Server task role: only ECS-Exec (SSM Messages) permissions are
# attached. The container itself doesn't make AWS API calls — secrets are
# injected via the execution role's `secretsmanager:GetSecretValue` policy.

resource "aws_iam_role" "server" {
  name               = "${local.name}-server-task-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

# Required by `enable_execute_command = true` on the ECS service.
# Without these, ECS service still starts, but `aws ecs execute-command`
# returns TargetNotConnectedException. Resource must be "*" per AWS docs.
resource "aws_iam_role_policy" "server_ecs_exec" {
  name = "${local.name}-server-ecs-exec"
  role = aws_iam_role.server.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "ssmmessages:CreateControlChannel",
        "ssmmessages:CreateDataChannel",
        "ssmmessages:OpenControlChannel",
        "ssmmessages:OpenDataChannel"
      ]
      Resource = "*"
    }]
  })
}

# Flow task role: used by ephemeral flow Fargate tasks.
# Empty for homework — placeholder for future flow-specific permissions (S3, etc).

resource "aws_iam_role" "flow_task" {
  name               = "${local.name}-flow-task-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

# Worker task role: needs ecs:RunTask + iam:PassRole to dispatch flow tasks.

resource "aws_iam_role" "worker" {
  name               = "${local.name}-worker-task-role"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

resource "aws_iam_role_policy" "worker_dispatch" {
  name = "${local.name}-worker-ecs-dispatch"
  role = aws_iam_role.worker.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ECSTaskDefinitionMgmt"
        Effect = "Allow"
        Action = [
          "ecs:RegisterTaskDefinition",
          "ecs:DeregisterTaskDefinition",
          "ecs:DescribeTaskDefinition",
          "ecs:TagResource",
          "ec2:DescribeSubnets",
          "ec2:DescribeVpcs"
        ]
        Resource = "*"
      },
      {
        Sid    = "ECSRunTaskInOurCluster"
        Effect = "Allow"
        Action = [
          "ecs:RunTask",
          "ecs:StopTask",
          "ecs:DescribeTasks",
          "ecs:ListTasks"
        ]
        Resource = "*"
        Condition = {
          ArnEquals = {
            "ecs:cluster" = "arn:aws:ecs:${var.region}:${local.account_id}:cluster/${local.name}-cluster"
          }
        }
      },
      {
        Sid    = "PassRoleToFlowTasks"
        Effect = "Allow"
        Action = "iam:PassRole"
        Resource = [
          aws_iam_role.flow_task.arn,
          aws_iam_role.ecs_task_execution.arn
        ]
      },
      {
        Sid    = "ReadFlowLogs"
        Effect = "Allow"
        Action = [
          "logs:GetLogEvents",
          "logs:DescribeLogStreams"
        ]
        Resource = "*"
      },
      {
        # Required by `enable_execute_command = true` on the worker service.
        # Without these, `aws ecs execute-command` against the worker fails
        # with TargetNotConnectedException. Resource must be "*".
        Sid    = "ECSExecSSMMessages"
        Effect = "Allow"
        Action = [
          "ssmmessages:CreateControlChannel",
          "ssmmessages:CreateDataChannel",
          "ssmmessages:OpenControlChannel",
          "ssmmessages:OpenDataChannel"
        ]
        Resource = "*"
      }
    ]
  })
}
