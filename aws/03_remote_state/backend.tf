# backend は state の保存先を決める設定である。
# backend ブロックがないときは、ローカルの terraform.tfstate に保存される。
#
# state を置くバケットは、このモジュール自身が作る。
# バケットができる前は S3 backend を使えないため、最初はコメントアウトしておく。
# README の手順でバケットを作ったあと、下のブロックのコメントを外す。
#
# bucket はここに書かない。バケット名は apply するまで決まらず、
# backend ブロックでは variable やリソースの参照も使えないためである。
# init のときに -backend-config="bucket=..." で渡す(partial configuration)。

# terraform {
#   backend "s3" {
#     key          = "03_remote_state/terraform.tfstate"
#     region       = "ap-northeast-1"
#     encrypt      = true
#     use_lockfile = true
#   }
# }
