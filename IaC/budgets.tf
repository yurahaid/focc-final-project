resource "aws_budgets_budget" "monthly" {
  name              = "${local.name}-monthly"
  budget_type       = "COST"
  limit_amount      = tostring(var.monthly_budget_usd)
  limit_unit        = "USD"
  time_unit         = "MONTHLY"

  # AWS Budgets TagKeyValue cost filter requires the literal "user:<Key>$<Value>"
  # format. In Terraform, "$${...}" escapes to literal "${...}" (not what we want).
  # Use format() so the produced string is literally e.g. "user:Project$prefect-aws".
  cost_filter {
    name   = "TagKeyValue"
    values = [format("user:Project$%s", var.project_name)]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.alert_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.alert_email]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 120
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.alert_email]
  }
}

# NOTE: AWS Cost Anomaly Detection allows only 1 DIMENSIONAL anomaly monitor
# per account. New AWS accounts ship with a default dimensional monitor
# pre-created, which fills that quota and prevents creating another via TF
# (ValidationException: "Limit exceeded on dimensional spend monitor creation").
#
# The default monitor still runs and detects anomalies — it just doesn't have
# our subscription wired up via TF. To get email alerts, attach a subscription
# manually in Console:
#   Billing → Cost Anomaly Detection → Subscriptions → Create subscription
# pointing at the default monitor with our alert_email and a $10 threshold.
#
# Alternatively, switch to monitor_type = "CUSTOM" with explicit dimensions
# (different quota) — overkill for homework.
