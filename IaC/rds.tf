resource "random_password" "rds" {
  length  = 32
  special = true
  # Restricted special chars: only those that are URL-safe inside a Postgres
  # connection string userinfo segment. Excludes: `@ : / ? # [ ] ! & = + %`
  # which would either delimit the URL or require percent-encoding in
  # `aws_secretsmanager_secret_version.rds_connection_url`. Including them
  # silently corrupts the connection URL and Prefect Server fails DB migration.
  override_special = "-_.~"
}

resource "aws_secretsmanager_secret" "rds_password" {
  name                    = "${local.name}/rds/password"
  description             = "RDS master password for Prefect Server"
  recovery_window_in_days = 0 # immediate delete on terraform destroy (homework)
}

resource "aws_secretsmanager_secret_version" "rds_password" {
  secret_id     = aws_secretsmanager_secret.rds_password.id
  secret_string = random_password.rds.result
}

resource "aws_db_subnet_group" "main" {
  name       = "${local.name}-db-subnet-group"
  subnet_ids = aws_subnet.private[*].id # both AZs — required by AWS even for single-AZ instance

  tags = {
    Name = "${local.name}-db-subnet-group"
  }
}

resource "aws_db_instance" "prefect" {
  identifier     = "${local.name}-postgres"
  engine         = "postgres"
  engine_version = var.rds_engine_version
  instance_class = var.rds_instance_class

  allocated_storage     = 20
  max_allocated_storage = 100
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = "prefect"
  username = "prefect_admin"
  password = random_password.rds.result
  port     = 5432

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false
  multi_az               = false # single-AZ per design (cost trade-off)

  # AWS Free Tier limits backup retention; setting to 0 disables automated
  # backups entirely. Acceptable for a homework demo DB. For production, raise
  # to 7+ and remove account-level Free Tier (or upgrade to a paid tier).
  backup_retention_period = 0
  maintenance_window      = "sun:04:30-sun:05:30"

  # NOTE: Performance Insights is NOT supported on db.t2.micro/small or
  # db.t3.micro/small. Enabling it on db.t3.micro causes RDS create to fail
  # with InvalidParameterCombination. Leave disabled here; bump the instance
  # class if Performance Insights is needed.
  performance_insights_enabled = false
  monitoring_interval          = 0 # disable enhanced monitoring (saves $2/mo)

  # Homework convenience: allow easy destroy/recreate
  skip_final_snapshot      = true
  delete_automated_backups = true
  deletion_protection      = false

  apply_immediately = true # propagate changes immediately, not at next maintenance window

  tags = {
    Name = "${local.name}-postgres"
  }
}

# Convenience secret: full connection URL for Prefect Server's
# PREFECT_API_DATABASE_CONNECTION_URL env var.

resource "aws_secretsmanager_secret" "rds_connection_url" {
  name                    = "${local.name}/rds/connection-url"
  description             = "Full PostgreSQL connection URL for Prefect"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "rds_connection_url" {
  secret_id = aws_secretsmanager_secret.rds_connection_url.id
  secret_string = format(
    "postgresql+asyncpg://%s:%s@%s:%d/%s",
    aws_db_instance.prefect.username,
    random_password.rds.result,
    aws_db_instance.prefect.address,
    aws_db_instance.prefect.port,
    aws_db_instance.prefect.db_name
  )
}

# Basic auth credentials for Prefect Server UI (since we have no HTTPS).
# Format: "username:password" — Prefect 3.x uses this exactly.

resource "random_password" "auth" {
  length  = 24
  special = false # avoid URL-encoding issues in PREFECT_API_AUTH_STRING
}

resource "aws_secretsmanager_secret" "auth_string" {
  name                    = "${local.name}/server/auth-string"
  description             = "Prefect Server basic auth: username:password"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "auth_string" {
  secret_id     = aws_secretsmanager_secret.auth_string.id
  secret_string = "admin:${random_password.auth.result}"
}
