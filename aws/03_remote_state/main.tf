resource "aws_s3_bucket" "state" {
  bucket_prefix = "practice-terraform-03-"

  # 演習用なので、state のオブジェクトが残っていても destroy で消せるようにする。
  # 実運用の state バケットでは true にしない。
  force_destroy = true
}

# state を誤って壊しても前のバージョンに戻せるよう、バージョニングを有効にする。
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

# state にはリソースの属性がそのまま入り、秘密情報を含むことがある。
resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket = aws_s3_bucket.state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
