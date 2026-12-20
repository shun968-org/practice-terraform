locals {
  name_prefix = "practice-terraform-28"

  # 操作の一覧。キーが操作名で、関数、ロール、API Gateway の統合とルートを、
  # この一覧から for_each で作る。
  #
  # REST スタイルでは、パスに「対象のリソース」を書き、操作はメソッドで表す。
  # list と create、get と delete は、それぞれパスが同じでメソッドだけが違う。
  # route_key は「メソッド パス」の形で、API Gateway はこの組み合わせで送り分ける。
  operations = {
    create = {
      route_key        = "POST /api/orders"
      dynamodb_actions = ["dynamodb:PutItem"]
    }
    delete = {
      route_key        = "DELETE /api/orders/{id}"
      dynamodb_actions = ["dynamodb:DeleteItem"]
    }
    get = {
      route_key        = "GET /api/orders/{id}"
      dynamodb_actions = ["dynamodb:GetItem"]
    }
    list = {
      route_key        = "GET /api/orders"
      dynamodb_actions = ["dynamodb:Scan"]
    }
  }
}
