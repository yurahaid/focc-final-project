variable "region" {
  description = "AWS region for all resources"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used for resource naming and tagging"
  type        = string
  default     = "prefect-aws"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "homework"
}

variable "owner" {
  description = "Owner identifier for tagging — set in terraform.tfvars"
  type        = string
}

variable "alert_email" {
  description = "Email for SNS alerts and Budget notifications — set in terraform.tfvars"
  type        = string

  validation {
    condition     = can(regex("^[^@]+@[^@]+\\.[^@]+$", var.alert_email))
    error_message = "alert_email must be a valid email address."
  }
}

variable "aws_account_id" {
  description = "AWS account ID (must match credentials used by Terraform) — set in terraform.tfvars"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "aws_account_id must be a 12-digit AWS account ID."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "azs" {
  description = "Availability zones (must be 2 — required by ALB and RDS subnet group)"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]

  validation {
    condition     = length(var.azs) == 2
    error_message = "Exactly 2 AZs required for ALB and RDS subnet group."
  }
}

variable "public_subnet_cidrs" {
  description = "CIDRs for public subnets, one per AZ"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "CIDRs for private subnets, one per AZ"
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "rds_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.micro"
}

variable "rds_engine_version" {
  description = "PostgreSQL major.minor version"
  type        = string
  default     = "18.3"
}

variable "monthly_budget_usd" {
  description = "Monthly cost budget cap in USD"
  type        = number
  default     = 30
}

variable "prefect_image_tag" {
  description = "Tag for prefecthq/prefect image (pinned for reproducibility)"
  type        = string
  default     = "3.6.28-python3.12"
}

variable "prefect_aws_image_tag" {
  description = "Tag for prefecthq/prefect-aws image (must match prefect version)"
  type        = string
  default     = "0.7.7-python3.12-prefect3.6.28"
}
