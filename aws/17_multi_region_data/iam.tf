# S3 がレプリケーションを実行するときに引き受ける IAM ロール。
# IAM はグローバルサービスのため、どちらの provider で作っても同じである。

# 信頼ポリシー: このロールを引き受けられるのは S3 サービスだけにする。
data "aws_iam_policy_document" "replication_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["s3.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "replication" {
  name_prefix        = "practice-terraform-17-"
  assume_role_policy = data.aws_iam_policy_document.replication_assume_role.json
}

# 権限ポリシー: 元のバケットから読み、先のバケットへ書く権限だけを与える。
data "aws_iam_policy_document" "replication" {
  # 元のバケットのレプリケーション設定と、オブジェクトの一覧を読む。
  statement {
    actions = [
      "s3:GetReplicationConfiguration",
      "s3:ListBucket",
    ]
    resources = [aws_s3_bucket.source.arn]
  }

  # 元のオブジェクトの各バージョンと、その ACL、タグを読む。
  statement {
    actions = [
      "s3:GetObjectVersionForReplication",
      "s3:GetObjectVersionAcl",
      "s3:GetObjectVersionTagging",
    ]
    resources = ["${aws_s3_bucket.source.arn}/*"]
  }

  # 先のバケットにオブジェクト、削除マーカー、タグを複製する。
  statement {
    actions = [
      "s3:ReplicateObject",
      "s3:ReplicateDelete",
      "s3:ReplicateTags",
    ]
    resources = ["${aws_s3_bucket.destination.arn}/*"]
  }
}

resource "aws_iam_role_policy" "replication" {
  name_prefix = "replication-"
  role        = aws_iam_role.replication.id
  policy      = data.aws_iam_policy_document.replication.json
}
