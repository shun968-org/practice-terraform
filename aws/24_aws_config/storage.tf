data "aws_caller_identity" "current" {}

# 設定履歴とスナップショットの配信先バケットである。
# 練習用なので、中身が残っていても destroy で消せるようにする。
resource "aws_s3_bucket" "delivery" {
  bucket_prefix = "${local.name_prefix}-delivery-"
  force_destroy = true
}

# サービスリンクロールは S3 に書き込む権限を持たない。
# AWS Config はサービスプリンシパル(config.amazonaws.com)として配信するため、
# バケットポリシーで許可する。内容は AWS のドキュメントが示す 3 つの statement である。
# aws:SourceAccount の条件で、自分のアカウントの AWS Config だけに絞る。
data "aws_iam_policy_document" "delivery" {
  statement {
    sid       = "AWSConfigBucketPermissionsCheck"
    actions   = ["s3:GetBucketAcl"]
    resources = [aws_s3_bucket.delivery.arn]

    principals {
      type        = "Service"
      identifiers = ["config.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid       = "AWSConfigBucketExistenceCheck"
    actions   = ["s3:ListBucket"]
    resources = [aws_s3_bucket.delivery.arn]

    principals {
      type        = "Service"
      identifiers = ["config.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }

  statement {
    sid     = "AWSConfigBucketDelivery"
    actions = ["s3:PutObject"]

    # AWS Config は AWSLogs/<アカウント ID>/Config/ の下にだけ書き込む。
    resources = [
      "${aws_s3_bucket.delivery.arn}/AWSLogs/${data.aws_caller_identity.current.account_id}/Config/*",
    ]

    principals {
      type        = "Service"
      identifiers = ["config.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "s3:x-amz-acl"
      values   = ["bucket-owner-full-control"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_s3_bucket_policy" "delivery" {
  bucket = aws_s3_bucket.delivery.id
  policy = data.aws_iam_policy_document.delivery.json
}
