# Lambda が AWS の API(S3)を呼べるかどうかを確かめるためのバケットである。
# 関数はここに置いた 1 つのオブジェクトを読み取り、結果を ALB に返す。
resource "aws_s3_bucket" "this" {
  bucket_prefix = "practice-terraform-08-"

  # 演習用のため、オブジェクトが残っていても destroy で削除できるようにする。
  force_destroy = true
}

resource "aws_s3_object" "message" {
  bucket       = aws_s3_bucket.this.id
  key          = "message.txt"
  content      = "Hello from S3"
  content_type = "text/plain"
}
