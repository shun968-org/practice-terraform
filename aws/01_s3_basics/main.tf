resource "aws_s3_bucket" "this" {
  bucket_prefix = local.bucket_prefix

  # バージョニングを有効にすると、オブジェクトを消しても旧バージョンが残る。
  # 演習用なので、中身が残っていても destroy でバケットごと消せるようにする。
  force_destroy = true
}

# バケットの設定は、バケット本体とは別のリソースとして定義する。
# bucket に aws_s3_bucket.this.id を渡すことで、どのバケットの設定かを示す。
# この参照により、Terraform は「バケット → 設定」の順に作成する。
resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = "Enabled"
  }
}

# SSE-S3(S3 が管理する鍵)でデフォルト暗号化する。
# 新しいバケットは何も書かなくても SSE-S3 で暗号化されるが、
# 意図した設定であることをコードに残すために明示する。
# AES256 は SSE-S3 を指す。KMS の鍵を使う SSE-KMS(aws:kms)とは別の方式である。
resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# ACL とバケットポリシーの両方で、パブリック公開を禁止する。
# 新しいバケットは何も書かなくても 4 項目すべてが有効になるが、
# 明示しておくと、誰かが設定を外したときに plan の差分で気付ける。
resource "aws_s3_bucket_public_access_block" "this" {
  bucket = aws_s3_bucket.this.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}
