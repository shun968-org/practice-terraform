locals {
  name_prefix = "practice-terraform-29"

  # 操作の一覧。キーが操作名で、関数、ロール、関数 URL、CloudFront の
  # オリジンと振り分けルールを、この一覧から for_each で作る。
  #
  # requires_auth が true の操作は、関数の中でトークンを確かめる。
  # health はログインの前に呼べる操作で、トークンを確かめない。
  operations = {
    cancel = {
      path             = "/api/orders/cancel"
      requires_auth    = true
      dynamodb_actions = ["dynamodb:DeleteItem"]
    }
    create = {
      path             = "/api/orders/create"
      requires_auth    = true
      dynamodb_actions = ["dynamodb:PutItem"]
    }
    get = {
      path             = "/api/orders/get"
      requires_auth    = true
      dynamodb_actions = ["dynamodb:GetItem"]
    }
    health = {
      path             = "/api/health"
      requires_auth    = false
      dynamodb_actions = []
    }
    list = {
      path             = "/api/orders/list"
      requires_auth    = true
      dynamodb_actions = ["dynamodb:Query"]
    }
  }
}
