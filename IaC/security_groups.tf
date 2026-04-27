# ALB SG: accepts HTTP from internet, forwards to server-sg on 4200

resource "aws_security_group" "alb" {
  name        = "${local.name}-alb-sg"
  description = "ALB ingress from internet"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name}-alb-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP from anywhere"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

# Server SG: accepts 4200 from ALB only

resource "aws_security_group" "server" {
  name        = "${local.name}-server-sg"
  description = "Prefect Server: 4200 from ALB only"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name}-server-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "server_from_alb" {
  security_group_id            = aws_security_group.server.id
  description                  = "Prefect API/UI from ALB"
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = 4200
  to_port                      = 4200
  ip_protocol                  = "tcp"
}

# Now add the matching alb-sg outbound to server-sg
resource "aws_vpc_security_group_egress_rule" "alb_to_server" {
  security_group_id            = aws_security_group.alb.id
  description                  = "Forward to Prefect Server"
  referenced_security_group_id = aws_security_group.server.id
  from_port                    = 4200
  to_port                      = 4200
  ip_protocol                  = "tcp"
}

# Worker SG: no inbound; outbound 443 to internet (covers ALB-via-DNS and AWS API)

resource "aws_security_group" "worker" {
  name        = "${local.name}-worker-sg"
  description = "Prefect Worker: no inbound, outbound 443"
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name}-worker-sg"
  }
}

resource "aws_vpc_security_group_egress_rule" "worker_https" {
  security_group_id = aws_security_group.worker.id
  description       = "HTTPS to ALB (via DNS) and AWS APIs"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "worker_http" {
  security_group_id = aws_security_group.worker.id
  description       = "HTTP to ALB (we are HTTP-only for homework)"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

# RDS SG: accepts 5432 from server-sg (and worker-sg for future flow access)

resource "aws_security_group" "rds" {
  name        = "${local.name}-rds-sg"
  description = "RDS PostgreSQL: 5432 from server and worker only"
  vpc_id      = aws_vpc.main.id

  # Explicit no-egress: RDS does not initiate connections.
  # Without this, provider behavior re. the default allow-all egress is ambiguous.
  egress = []

  tags = {
    Name = "${local.name}-rds-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_server" {
  security_group_id            = aws_security_group.rds.id
  description                  = "Postgres from Prefect Server"
  referenced_security_group_id = aws_security_group.server.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_worker" {
  security_group_id            = aws_security_group.rds.id
  description                  = "Postgres from Prefect Worker (for future flows)"
  referenced_security_group_id = aws_security_group.worker.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

# Server's outbound: to RDS, plus 443 for AWS API
resource "aws_vpc_security_group_egress_rule" "server_to_rds" {
  security_group_id            = aws_security_group.server.id
  description                  = "Postgres to RDS"
  referenced_security_group_id = aws_security_group.rds.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "server_https" {
  security_group_id = aws_security_group.server.id
  description       = "HTTPS to AWS APIs (Secrets Manager, CloudWatch)"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}
