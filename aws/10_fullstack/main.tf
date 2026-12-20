# ルートモジュールは「部品をつなぐ」ことだけを担当する。
# 各部品の中身は modules/<名前>/ にあり、ここでは入力(variable)に値を渡し、
# 出力(output)を別のモジュールの入力へ渡している。
# module.<名前>.<output 名> という参照が、モジュール間の依存関係になる。

# ---------------------------------------------------------------------------
# バックエンド: DSQL → Lambda → ALB
# ---------------------------------------------------------------------------

module "database" {
  source = "./modules/database"

  name = var.name_prefix
}

module "api_function" {
  source = "./modules/api_function"

  name             = "${var.name_prefix}-api"
  dsql_cluster_arn = module.database.cluster_arn
  dsql_endpoint    = module.database.endpoint

  # pip で入れたドライバーの置き場所。ビルドはルートモジュール側で行うため、
  # path.root(terraform を実行したディレクトリ)からの位置を渡す。
  layer_source_dir = "${path.root}/build/layer"
}

module "network" {
  source = "./modules/network"

  name     = var.name_prefix
  vpc_cidr = var.vpc_cidr
}

module "alb" {
  source = "./modules/alb"

  name                 = var.name_prefix
  vpc_id               = module.network.vpc_id
  subnet_ids           = module.network.public_subnet_ids
  lambda_function_arn  = module.api_function.function_arn
  lambda_function_name = module.api_function.function_name
}

# ---------------------------------------------------------------------------
# フロントエンド: S3 → CloudFront
# ---------------------------------------------------------------------------

module "static_site" {
  source = "./modules/static_site"

  bucket_prefix = "${var.name_prefix}-"
  source_dir    = "${path.root}/site"
}

module "cdn" {
  source = "./modules/cdn"

  name                           = var.name_prefix
  s3_bucket_regional_domain_name = module.static_site.bucket_regional_domain_name
  alb_dns_name                   = module.alb.dns_name
}

# ---------------------------------------------------------------------------
# モジュールをまたぐ設定
# ---------------------------------------------------------------------------

# バケットポリシーは「バケット」と「ディストリビューション」の両方を参照する。
# どちらのモジュールにも属さない接着部分なので、ルートモジュールに置く。
# static_site に入れると cdn の出力が必要になり、cdn は static_site の出力を
# 使っているため、モジュール同士が互いに依存してしまう。
data "aws_iam_policy_document" "site_bucket" {
  statement {
    sid       = "AllowCloudFrontRead"
    actions   = ["s3:GetObject"]
    resources = ["${module.static_site.bucket_arn}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    # CloudFront 全体ではなく、このディストリビューションだけに読み取りを許す。
    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [module.cdn.distribution_arn]
    }
  }
}

resource "aws_s3_bucket_policy" "site" {
  bucket = module.static_site.bucket_id
  policy = data.aws_iam_policy_document.site_bucket.json
}
