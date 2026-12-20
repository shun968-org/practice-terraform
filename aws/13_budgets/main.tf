data "aws_caller_identity" "current" {}

# 予算アラートを受け取るトピック。
# AWS Budgets は暗号化されたトピックに追加の KMS 権限を必要とするため、暗号化しない。
resource "aws_sns_topic" "budgets" {
  name = "${local.name_prefix}-budgets"
}

# トピックポリシー: AWS Budgets からの発行を許可する。
# 発行元を自アカウントの予算に絞る(混乱した代理問題の対策)。
# Budgets はグローバルサービスのため、ARN のリージョン部分は空である。
data "aws_iam_policy_document" "budgets_topic" {
  statement {
    sid       = "AllowBudgets"
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.budgets.arn]

    principals {
      type        = "Service"
      identifiers = ["budgets.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values = [
        "arn:aws:budgets::${data.aws_caller_identity.current.account_id}:*",
      ]
    }
  }
}

resource "aws_sns_topic_policy" "budgets" {
  arn    = aws_sns_topic.budgets.arn
  policy = data.aws_iam_policy_document.budgets_topic.json
}

# 月次のコスト予算。アカウント全体の料金を対象にする。
resource "aws_budgets_budget" "monthly" {
  name         = "${local.name_prefix}-monthly"
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = tostring(var.budget_limit_usd)
  limit_unit   = "USD"

  # 実績が予算の 80% を超えたら通知する。
  notification {
    notification_type         = "ACTUAL"
    comparison_operator       = "GREATER_THAN"
    threshold                 = 80
    threshold_type            = "PERCENTAGE"
    subscriber_sns_topic_arns = [aws_sns_topic.budgets.arn]
  }

  # 月末の着地予測が予算の 100% を超えたら通知する。
  notification {
    notification_type         = "FORECASTED"
    comparison_operator       = "GREATER_THAN"
    threshold                 = 100
    threshold_type            = "PERCENTAGE"
    subscriber_sns_topic_arns = [aws_sns_topic.budgets.arn]
  }

  # Budgets は通知先のトピックに発行できるかを確認する。
  # トピックの ARN だけを参照するとポリシーより先に作られることがあるため、
  # ポリシーへの依存を明示する。
  depends_on = [aws_sns_topic_policy.budgets]
}
