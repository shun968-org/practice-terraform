# CloudFront に付ける Web ACL。scope が CLOUDFRONT のものは us-east-1 に作る。
# 画面(S3)と API(関数 URL)のどちらへのリクエストも、ここで検査される。
resource "aws_wafv2_web_acl" "cloudfront" {
  provider = aws.us_east_1

  name        = "${local.name_prefix}-cloudfront"
  description = "Web ACL for the CloudFront distribution of 29_api_function_url_cognito"
  scope       = "CLOUDFRONT"

  # どのルールにも当てはまらないリクエストは通す。
  default_action {
    allow {}
  }

  # 同じ送信元 IP アドレスからのリクエストが上限を超えたら、拒否する。
  # 認証なしの経路(/api/health)にも効く。関数 URL には流量制限がないため、
  # 回数の制限は WAF が担う。
  rule {
    name     = "rate-limit-per-ip"
    priority = 0

    action {
      block {}
    }

    statement {
      rate_based_statement {
        aggregate_key_type    = "IP"
        evaluation_window_sec = 300
        limit                 = var.waf_rate_limit
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.name_prefix}-rate-limit-per-ip"
      sampled_requests_enabled   = true
    }
  }

  # AWS が用意しているルールのまとまり。よくある攻撃の形をしたリクエストを拒否する。
  # override_action の none は「まとまりの中の各ルールの動作をそのまま使う」意味である。
  rule {
    name     = "aws-common-rule-set"
    priority = 1

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.name_prefix}-aws-common-rule-set"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${local.name_prefix}-cloudfront"
    sampled_requests_enabled   = true
  }
}
