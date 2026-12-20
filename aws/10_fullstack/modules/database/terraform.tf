# モジュールは provider の設定を持たず、必要な provider と
# その最低バージョンだけを宣言する。
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0"
    }
  }
}
