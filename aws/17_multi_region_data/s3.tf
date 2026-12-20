# レプリケーション元のバケット(東京)。provider を指定しないため、
# デフォルトの provider が使われる。
resource "aws_s3_bucket" "source" {
  bucket_prefix = "practice-terraform-17-src-"

  # バージョニングを有効にすると旧バージョンが残り、通常はバケットを
  # 削除できない。演習用のため、destroy 時に中身ごと削除できるようにする。
  force_destroy = true
}

# レプリケーションは、元と先の両方でバージョニングが有効であることを
# 前提とする。
resource "aws_s3_bucket_versioning" "source" {
  bucket = aws_s3_bucket.source.id

  versioning_configuration {
    status = "Enabled"
  }
}

# レプリケーション先のバケット(大阪)。alias 付きの provider を指定する。
resource "aws_s3_bucket" "destination" {
  provider = aws.secondary

  bucket_prefix = "practice-terraform-17-dst-"
  force_destroy = true
}

# バケットに付随するリソースにも、バケットと同じ provider を指定する。
# 指定を忘れると東京のエンドポイントに大阪のバケットの操作を送ってしまう。
resource "aws_s3_bucket_versioning" "destination" {
  provider = aws.secondary

  bucket = aws_s3_bucket.destination.id

  versioning_configuration {
    status = "Enabled"
  }
}

# レプリケーション設定は、元のバケット側に付ける。
resource "aws_s3_bucket_replication_configuration" "this" {
  bucket = aws_s3_bucket.source.id
  role   = aws_iam_role.replication.arn

  rule {
    id     = "replicate-all"
    status = "Enabled"

    # 空の filter はバケット内のすべてのオブジェクトを対象にする。
    filter {}

    # filter を使う形式のルールでは、削除マーカーを複製するかどうかを
    # 明示する必要がある。有効にすると、元で削除したオブジェクトは
    # 先でも削除された状態(削除マーカーが付いた状態)になる。
    delete_marker_replication {
      status = "Enabled"
    }

    destination {
      bucket = aws_s3_bucket.destination.arn
    }
  }

  # 属性の参照だけでは「バージョニングを有効にした後」という順序が
  # Terraform に伝わらないため、depends_on で明示する。
  # ロールの権限が付く前にレプリケーションが始まらないよう、
  # ポリシーも待つ。
  depends_on = [
    aws_s3_bucket_versioning.source,
    aws_s3_bucket_versioning.destination,
    aws_iam_role_policy.replication,
  ]
}
