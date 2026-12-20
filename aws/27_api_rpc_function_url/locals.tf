locals {
  name_prefix = "practice-terraform-27"

  # 操作の一覧。キーが操作名で、関数、ロール、関数 URL、CloudFront の
  # オリジンと振り分けルールを、この一覧から for_each で作る。
  #
  # RPC スタイルでは、パスに「何をするか」を書く。操作ごとにパスが違うため、
  # パスしか見ない CloudFront でも、操作ごとの関数に送り分けられる。
  operations = {
    cancel = {
      path             = "/api/orders/cancel"
      dynamodb_actions = ["dynamodb:DeleteItem"]
    }
    create = {
      path             = "/api/orders/create"
      dynamodb_actions = ["dynamodb:PutItem"]
    }
    get = {
      path             = "/api/orders/get"
      dynamodb_actions = ["dynamodb:GetItem"]
    }
    list = {
      path             = "/api/orders/list"
      dynamodb_actions = ["dynamodb:Scan"]
    }
  }
}
