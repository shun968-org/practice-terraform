# 利用者を管理するユーザープール。
# 演習では、利用者を管理者(CLI)だけが作れるようにする。
# 誰でも登録できる設定にすると、確認用のメールや SMS を悪用される余地が生まれる。
resource "aws_cognito_user_pool" "main" {
  name = "${local.name_prefix}-users"

  admin_create_user_config {
    allow_admin_create_user_only = true
  }

  password_policy {
    minimum_length    = 12
    require_lowercase = true
    require_numbers   = true
    require_symbols   = false
    require_uppercase = true
  }
}

# 画面(ブラウザ)が使うアプリクライアント。
# ブラウザに置いたシークレットは秘密にならないため、シークレットは作らない。
resource "aws_cognito_user_pool_client" "web" {
  name         = "${local.name_prefix}-web"
  user_pool_id = aws_cognito_user_pool.main.id

  generate_secret = false

  # ユーザー名とパスワードを送ってトークンを受け取る流れを許可する。
  # 演習を短くするための選択である。本番では、パスワードを送らない SRP や、
  # Cognito のログイン画面(マネージドログイン)を使う。
  explicit_auth_flows = [
    "ALLOW_REFRESH_TOKEN_AUTH",
    "ALLOW_USER_PASSWORD_AUTH",
  ]

  # 利用者が存在するかどうかを、エラーの違いから推測されないようにする。
  prevent_user_existence_errors = "ENABLED"

  access_token_validity = 60

  token_validity_units {
    access_token = "minutes"
  }
}
