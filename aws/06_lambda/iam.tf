# 信頼ポリシー: 「誰がこのロールを引き受けられるか」を定義する。
# JSON を直接書かず、aws_iam_policy_document で HCL として組み立てる。
data "aws_iam_policy_document" "assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

# ロール名は IAM 内で一意である必要があるため、prefix だけを指定する。
resource "aws_iam_role" "lambda" {
  name_prefix        = "practice-terraform-06-"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

# 権限ポリシー: 「このロールが何をできるか」を定義する。
# ロググループは Terraform で作るため、logs:CreateLogGroup は許可しない。
# 書き込み先も、この関数のロググループの中だけに絞る。
data "aws_iam_policy_document" "logs" {
  statement {
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = ["${aws_cloudwatch_log_group.lambda.arn}:*"]
  }
}

resource "aws_iam_role_policy" "logs" {
  name   = "write-logs"
  role   = aws_iam_role.lambda.id
  policy = data.aws_iam_policy_document.logs.json
}
