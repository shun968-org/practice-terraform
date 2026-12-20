# バケット名は全世界で一意である必要があるため、prefix だけを指定して
# 残りを Terraform に自動生成させる。
resource "aws_s3_bucket" "this" {
  bucket_prefix = "practice-terraform-00-"
}
