resource "aws_ecs_task_definition" "server" {
  family                   = "${local.name}-server"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.ecs_task_execution.arn
  task_role_arn            = aws_iam_role.server.arn

  # Wait for the image to be in ECR before defining the task
  depends_on = [null_resource.push_prefect_image]

  container_definitions = jsonencode([{
    name      = "prefect-server"
    image     = "${aws_ecr_repository.prefect.repository_url}:${var.prefect_image_tag}"
    essential = true

    command = [
      "prefect", "server", "start",
      "--host", "0.0.0.0",
      "--port", "4200"
    ]

    portMappings = [{
      containerPort = 4200
      protocol      = "tcp"
    }]

    environment = [
      { name = "PREFECT_API_DATABASE_MIGRATE_ON_START", value = "true" },
      { name = "PREFECT_SERVER_API_HOST", value = "0.0.0.0" },
      { name = "PREFECT_SERVER_API_PORT", value = "4200" },
      { name = "PREFECT_API_URL", value = "http://${aws_lb.main.dns_name}/api" }
    ]

    secrets = [
      {
        name      = "PREFECT_API_DATABASE_CONNECTION_URL"
        valueFrom = aws_secretsmanager_secret.rds_connection_url.arn
      },
      {
        name      = "PREFECT_SERVER_API_AUTH_STRING"
        valueFrom = aws_secretsmanager_secret.auth_string.arn
      }
    ]

    # No container-level healthCheck: ALB target group health check on /api/health
    # is sufficient and is integrated with ECS service scheduling.
    # The prefecthq/prefect:3.6.28-python3.12 image is python:slim-based and lacks curl.

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.server.name
        awslogs-region        = var.region
        awslogs-stream-prefix = "server"
      }
    }
  }])
}

resource "aws_ecs_service" "server" {
  name            = "${local.name}-server"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.server.arn
  desired_count   = 1

  # Homework cost optimization: Server on FARGATE_SPOT.
  # Acceptable tradeoff for a learning project — UI/API may briefly drop
  # if AWS reclaims capacity, but Worker auto-reconnects when Server returns.
  capacity_provider_strategy {
    capacity_provider = "FARGATE_SPOT"
    weight            = 1
    base              = 1
  }

  network_configuration {
    subnets          = [aws_subnet.private[0].id] # single-AZ pinning
    security_groups  = [aws_security_group.server.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.server.arn
    container_name   = "prefect-server"
    container_port   = 4200
  }

  health_check_grace_period_seconds = 180 # allow time for DB migrations on first start

  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  enable_execute_command = true # allows `aws ecs execute-command` for debugging

  depends_on = [
    aws_lb_listener.http,
    aws_iam_role_policy.ecs_task_execution_secrets
  ]

  lifecycle {
    ignore_changes = [desired_count] # Auto Scaling controls this
  }
}

resource "aws_appautoscaling_target" "server" {
  max_capacity       = 3
  min_capacity       = 1
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.server.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

resource "aws_appautoscaling_policy" "server_cpu" {
  name               = "${local.name}-server-cpu-tracking"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.server.resource_id
  scalable_dimension = aws_appautoscaling_target.server.scalable_dimension
  service_namespace  = aws_appautoscaling_target.server.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    target_value       = 70.0
    scale_in_cooldown  = 300
    scale_out_cooldown = 60
  }
}
