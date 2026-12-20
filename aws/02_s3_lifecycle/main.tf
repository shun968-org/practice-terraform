resource "aws_s3_bucket" "this" {
  bucket_prefix = "practice-terraform-02-"

  # 演習用なので、旧バージョンが残っていても destroy で消せるようにする。
  force_destroy = true
}

# 旧バージョンを扱うルールは、バージョニングが有効なバケットでだけ意味を持つ。
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

# ライフサイクル設定は 1 バケットに 1 つで、その中に rule ブロックを複数書く。
# rule の中にさらに filter や transition などのブロックが入れ子になる。
resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  # 属性の参照がないため、バージョニングを先に設定する順序を明示する。
  depends_on = [aws_s3_bucket_versioning.this]

  # ルール 1: logs/ 配下だけを対象に、古くなるほど安いクラスへ移して最後に消す。
  rule {
    id     = "logs-tiering"
    status = "Enabled"

    filter {
      prefix = "logs/"
    }

    # 同じ種類のブロックは繰り返し書ける。
    transition {
      days          = var.log_ia_days
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = var.log_glacier_days
      storage_class = "GLACIER_IR"
    }

    # バージョニングが有効な場合、期限切れでは削除マーカーが付くだけで、
    # 元のデータは旧バージョンとして残る。実際に消すのはルール 2 である。
    expiration {
      days = var.log_expiration_days
    }
  }

  # ルール 2: バケット全体を対象に、放置すると料金がかかり続けるものを掃除する。
  rule {
    id     = "cleanup"
    status = "Enabled"

    # 空の filter はバケット内のすべてのオブジェクトを対象にする。
    filter {}

    noncurrent_version_expiration {
      noncurrent_days = var.noncurrent_expiration_days
    }

    # 途中で止まったマルチパートアップロードのパートは一覧に見えないまま残る。
    abort_incomplete_multipart_upload {
      days_after_initiation = var.abort_multipart_days
    }
  }
}
