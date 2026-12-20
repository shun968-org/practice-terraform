# Lambda サービスがこのロールを引き受けることを許可する信頼ポリシー。
data "aws_iam_policy_document" "assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda" {
  name_prefix        = "${var.name_prefix}-"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

data "aws_iam_policy_document" "lambda" {
  # DSQL にはパスワードがない。IAM ポリシーで「このクラスターに admin
  # ロールで接続してよい」と許可された主体だけが、有効なトークンを作れる。
  # カスタムのデータベースロールで接続する場合は dsql:DbConnect を使う。
  statement {
    sid       = "ConnectToDsqlAsAdmin"
    actions   = ["dsql:DbConnectAdmin"]
    resources = [aws_dsql_cluster.this.arn]
  }

  # ログの書き込み先を、この関数のロググループだけに絞る。
  statement {
    sid       = "WriteLogs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.lambda.arn}:*"]
  }
}

resource "aws_iam_role_policy" "lambda" {
  name   = "dsql-connect-and-logs"
  role   = aws_iam_role.lambda.id
  policy = data.aws_iam_policy_document.lambda.json
}
