# Lambda 関数と、その実行に必要なロール・ロググループを定義する。
# 内容は 06_lambda と同じ考え方である。デフォルトでは関数を VPC の外に置く。
# ALB は Lambda のサービス API 経由で関数を呼ぶため、VPC に入れる必要がない。
# lambda_in_vpc = true にすると、関数をプライベートサブネットに接続する。
data "archive_file" "lambda" {
  type        = "zip"
  source_file = "${path.module}/src/handler.py"
  output_path = "${path.module}/build/hello.zip"
}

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

resource "aws_iam_role" "lambda" {
  name_prefix        = "${local.name}-"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
}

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

# 関数が読み取るオブジェクト 1 つだけに s3:GetObject を許可する。
data "aws_iam_policy_document" "s3_read" {
  statement {
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.this.arn}/${aws_s3_object.message.key}"]
  }
}

resource "aws_iam_role_policy" "s3_read" {
  name   = "read-message-object"
  role   = aws_iam_role.lambda.id
  policy = data.aws_iam_policy_document.s3_read.json
}

# VPC に接続する関数は、サブネットに ENI(ネットワークインターフェイス)を持つ。
# Lambda はこの ENI の作成と削除に実行ロールの権限を使う。
# VPC から外すときの ENI の削除にも必要なため、変数の値にかかわらず常に付ける。
# この管理ポリシーはログの書き込み権限も含むが、上の write-logs も残しておく。
resource "aws_iam_role_policy_attachment" "vpc_access" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = var.log_retention_in_days
}

resource "aws_lambda_function" "this" {
  function_name = local.function_name
  role          = aws_iam_role.lambda.arn

  runtime       = "python3.13"
  handler       = "handler.handler"
  architectures = ["arm64"]

  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256

  # S3 に届かない場合、ハンドラーは数秒で読み取りをあきらめて結果を返す。
  # その待ち時間より長くして、関数がタイムアウトしないようにする。
  timeout = 15

  environment {
    variables = {
      BUCKET_NAME   = aws_s3_bucket.this.bucket
      OBJECT_KEY    = aws_s3_object.message.key
      LAMBDA_IN_VPC = tostring(var.lambda_in_vpc)
    }
  }

  # サブネットとセキュリティグループを指定すると、関数が VPC に接続される。
  # 両方が空のリストの場合は「VPC 設定なし」と同じ扱いになり、VPC の外で動く。
  # ブロックを常に書いて中身だけを切り替えるため、関数は置き換えにならない。
  vpc_config {
    subnet_ids         = var.lambda_in_vpc ? aws_subnet.private[*].id : []
    security_group_ids = var.lambda_in_vpc ? [aws_security_group.lambda.id] : []
  }

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.lambda.name
  }

  # 権限が付いてから関数を作り、関数が消えてから権限を外す。
  # 特に ENI の権限は、関数が VPC にいる間は外れてはならない。
  depends_on = [
    aws_iam_role_policy.logs,
    aws_iam_role_policy.s3_read,
    aws_iam_role_policy_attachment.vpc_access,
  ]
}
