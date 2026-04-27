# Self-Hosted Prefect on AWS

Self-hosted [Prefect 3](https://prefect.io/) workflow orchestration deployed on AWS via Terraform. Server, Worker, and ephemeral Flow Tasks all run on ECS Fargate; metadata in RDS PostgreSQL; public access through an ALB.

![Architecture](docs/architecture.drawio.png)

## Components

- **Prefect Server** — UI + REST API, ECS Fargate Spot, behind ALB, auto-scaled 1–3 tasks on CPU 70%
- **Prefect Worker** — `ecs` work pool, polls Server, dispatches each flow run as an ephemeral Fargate task via `ecs:RunTask`
- **RDS PostgreSQL 18.3** — `db.t3.micro`, single-AZ, encrypted at rest
- **ECR** — mirrors `prefecthq/prefect` and `prefecthq/prefect-aws`
- **Secrets Manager** — RDS password, connection URL, basic-auth credentials
- **CloudWatch + SNS** — 3 log groups, 6-widget dashboard, 7 alarms, email alerts
- **AWS Budgets** — $30/mo cap with 80/100/120% notifications
- **VPC** — 2 AZ skeleton, 4 subnets, 1 NAT GW (single-AZ workload for cost optimization)

## Prerequisites

- Terraform ≥ 1.6
- AWS CLI v2 with configured credentials (`~/.aws/credentials`)
- Docker (for image pushes during apply)
- Python 3.10+ with Prefect CLI (for deploying flows)

## Quick start

```bash
# 1. Configure your tfvars
cd IaC
cp terraform.tfvars.example terraform.tfvars
$EDITOR terraform.tfvars   # set owner, alert_email, aws_account_id

# 2. Deploy everything (~15 min — RDS is the slowest)
terraform init
terraform apply

# 3. Confirm SNS subscription email and activate Cost Allocation Tags
#    (Billing Console → User-defined tags → activate Project, Environment, Owner)

# 4. Get URL and credentials
terraform output -raw alb_dns_name
aws secretsmanager get-secret-value \
  --secret-id prefect-aws/server/auth-string \
  --query SecretString --output text
```

Open the URL in browser → log in with `admin:<password>` from Secrets Manager → Prefect UI.

## Deploy the demo flow

```bash
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export REGION=us-east-1

# Build and push the demo image (flow code baked in)
cd demo_flow
docker build --platform linux/amd64 \
  --build-arg ACCOUNT_ID=$ACCOUNT_ID \
  --build-arg REGION=$REGION \
  -t $ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com/prefect-aws/prefect:demo-hello-flow .
aws ecr get-login-password --region $REGION | \
  docker login --username AWS --password-stdin $ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com
docker push $ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com/prefect-aws/prefect:demo-hello-flow

# Deploy to Prefect Server
export PREFECT_API_URL="$(cd ../IaC && terraform output -raw alb_dns_name)/api"
export PREFECT_API_AUTH_STRING="$(aws secretsmanager get-secret-value \
  --secret-id prefect-aws/server/auth-string --query SecretString --output text)"
prefect deploy --all
prefect deployment run 'hello-flow/hello-flow-deployment'
```

Flow run appears in Prefect UI; an ephemeral Fargate task spawns in the ECS cluster, runs the flow, then exits.

## Cleanup

```bash
cd IaC
terraform destroy
```

NAT Gateway, RDS, Fargate stop billing immediately. Total homework cost under $20 if you destroy between sessions.

## Project layout

```
.
├── IaC/                    # Terraform — single file per concern
│   ├── network.tf          #   VPC, subnets, IGW, NAT, route tables
│   ├── security_groups.tf  #   4 SGs chained by reference
│   ├── iam.tf              #   4 task roles, least-privilege
│   ├── ecr.tf              #   2 repos with lifecycle policy
│   ├── ecr_push.tf         #   null_resource pushes images during apply
│   ├── rds.tf              #   PostgreSQL + secrets
│   ├── ecs_cluster.tf      #   Cluster + capacity providers
│   ├── ecs_server.tf       #   Server task def + service + auto-scaling
│   ├── ecs_worker.tf       #   Worker task def + service
│   ├── ecs_flow_task.tf    #   Ephemeral flow task template
│   ├── alb.tf              #   ALB + target group + listener
│   ├── monitoring.tf       #   Log groups, dashboard, 7 alarms, SNS
│   ├── budgets.tf          #   $30/mo budget
│   └── terraform.tfvars.example
├── demo_flow/              # Sample flow that runs on Fargate
│   ├── hello_flow.py
│   ├── Dockerfile          # Parameterised via ARG ACCOUNT_ID
│   └── prefect.yaml        # Templated via {{ $ACCOUNT_ID }}
└── docs/
    └── architecture.drawio # AWS-style diagram (open with diagrams.net)
```

## Path to production

This is a learning project. To productionise:

- Add HTTPS: ACM certificate + Route 53 + custom domain (currently HTTP-only)
- Multi-AZ workload: `multi_az = true` on RDS, increase Fargate `desired_count`
- RDS backups: bump `backup_retention_period` from 0 (Free Tier limit) to 7+
- Move image build/push out of Terraform into CI (GitHub Actions / CodeBuild)
- Remote Terraform state: S3 backend + DynamoDB lock table
- Tighten Prefect Server: replace basic auth with OIDC / Cognito

## License

MIT — see `LICENSE`.
