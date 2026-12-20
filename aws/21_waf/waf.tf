# CloudFront 用の Web ACL と、そこから参照する IP セットを定義する。
# どちらも scope が CLOUDFRONT のため、us-east-1 の provider で作る。

# 拒否したい送信元の一覧。空のままでも作成でき、その場合はどのリクエストにも一致しない。
resource "aws_wafv2_ip_set" "blocked" {
  provider = aws.us_east_1

  name               = "${local.name}-blocked"
  description        = "Block list for practice"
  scope              = "CLOUDFRONT"
  ip_address_version = "IPV4"
  addresses          = var.blocked_cidrs
}

resource "aws_wafv2_web_acl" "site" {
  provider = aws.us_east_1

  name        = "${local.name}-web-acl"
  description = "Practice web ACL for CloudFront"
  scope       = "CLOUDFRONT"

  # どのルールにも一致しなかったリクエストは通す。
  default_action {
    allow {}
  }

  # ブロック時に返す本文。どのルールで止まったかを curl で見分けやすくする。
  custom_response_body {
    key          = "blocked-ip"
    content_type = "TEXT_PLAIN"
    content      = "Blocked by WAF: your IP address is on the block list.\n"
  }

  custom_response_body {
    key          = "rate-limited"
    content_type = "TEXT_PLAIN"
    content      = "Blocked by WAF: too many requests. Try again later.\n"
  }

  # ルールは priority の小さい順に評価され、Block か Allow になった時点で評価が終わる。
  # 判定が軽く、確実に止めたいものから順に並べる。

  # 1. IP セットに載っている送信元を拒否する。
  rule {
    name     = "block-ip-set"
    priority = 0

    action {
      block {
        custom_response {
          response_code            = 403
          custom_response_body_key = "blocked-ip"
        }
      }
    }

    statement {
      ip_set_reference_statement {
        arn = aws_wafv2_ip_set.blocked.arn
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.name}-block-ip-set"
      sampled_requests_enabled   = true
    }
  }

  # 2. 同じ IP からのリクエストが、集計期間内に上限を超えたら拒否する。
  #    上限を下回ると自動で解除される。
  rule {
    name     = "rate-limit"
    priority = 1

    action {
      block {
        custom_response {
          response_code            = 429
          custom_response_body_key = "rate-limited"
        }
      }
    }

    statement {
      rate_based_statement {
        aggregate_key_type    = "IP"
        limit                 = var.rate_limit
        evaluation_window_sec = var.rate_limit_window_sec
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.name}-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  # 3. AWS マネージドルール(Core rule set)。XSS など一般的な攻撃パターンを検査する。
  rule {
    name     = "aws-common-rule-set"
    priority = 2

    # ルールグループには action ではなく override_action を書く。
    # - none : グループ内の各ルールが持つアクション(Block)をそのまま使う。
    # - count: 一致しても止めず、数えるだけにする。本番導入前の誤検知の確認に使う。
    override_action {
      dynamic "none" {
        for_each = var.managed_rules_enforce ? [1] : []
        content {}
      }

      dynamic "count" {
        for_each = var.managed_rules_enforce ? [] : [1]
        content {}
      }
    }

    statement {
      managed_rule_group_statement {
        vendor_name = "AWS"
        name        = "AWSManagedRulesCommonRuleSet"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.name}-aws-common-rule-set"
      sampled_requests_enabled   = true
    }
  }

  # Web ACL 全体のメトリクスとサンプルの設定。
  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${local.name}-web-acl"
    sampled_requests_enabled   = true
  }
}
