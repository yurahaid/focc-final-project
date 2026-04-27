resource "aws_ecs_task_definition" "worker" {
  family                   = "${local.name}-worker"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.ecs_task_execution.arn
  task_role_arn            = aws_iam_role.worker.arn

  # Wait for the image to be in ECR before defining the task
  depends_on = [null_resource.push_prefect_aws_image]

  container_definitions = jsonencode([{
    name      = "prefect-worker"
    image     = "${aws_ecr_repository.prefect_aws.repository_url}:${var.prefect_aws_image_tag}"
    essential = true

    command = [
      "prefect", "worker", "start",
      "--pool", "ecs-flow-pool",
      "--type", "ecs"
    ]

    environment = [
      { name = "PREFECT_API_URL", value = "http://${aws_lb.main.dns_name}/api" }
    ]

    secrets = [
      {
        name      = "PREFECT_API_AUTH_STRING"
        valueFrom = aws_secretsmanager_secret.auth_string.arn
      }
    ]

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.worker.name
        awslogs-region        = var.region
        awslogs-stream-prefix = "worker"
      }
    }
  }])
}

resource "aws_ecs_service" "worker" {
  name            = "${local.name}-worker"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.worker.arn
  desired_count   = 1

  # FARGATE_SPOT for the worker: ~70% cheaper than FARGATE, acceptable
  # interruption profile because the worker just polls for flow runs and
  # restarts cleanly. Note: ECS rejects setting both `launch_type` and
  # `capacity_provider_strategy` on the same service, so `launch_type` is
  # intentionally omitted here.
  capacity_provider_strategy {
    capacity_provider = "FARGATE_SPOT"
    weight            = 1
    base              = 1
  }

  network_configuration {
    subnets          = [aws_subnet.private[0].id] # single-AZ pinning
    security_groups  = [aws_security_group.worker.id]
    assign_public_ip = false
  }

  enable_execute_command = true

  deployment_minimum_healthy_percent = 0 # worker is single-instance — allow gap during deploy
  deployment_maximum_percent         = 100

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  depends_on = [
    aws_ecs_service.server, # worker needs server reachable
    aws_iam_role_policy.worker_dispatch
  ]
}
