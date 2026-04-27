# Template task definition used by Prefect Worker as the base for ephemeral flow runs.
# The Worker overrides command and env per flow run via ecs:RunTask.

resource "aws_ecs_task_definition" "flow_task" {
  family                   = "${local.name}-flow-task"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "512"
  memory                   = "1024"
  execution_role_arn       = aws_iam_role.ecs_task_execution.arn
  task_role_arn            = aws_iam_role.flow_task.arn

  # Wait for the image to be in ECR before defining the task
  depends_on = [null_resource.push_prefect_image]

  container_definitions = jsonencode([{
    name      = "flow-runner"
    image     = "${aws_ecr_repository.prefect.repository_url}:${var.prefect_image_tag}"
    essential = true

    # Worker injects command + env per flow run
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.flows.name
        awslogs-region        = var.region
        awslogs-stream-prefix = "flow"
      }
    }
  }])
}
