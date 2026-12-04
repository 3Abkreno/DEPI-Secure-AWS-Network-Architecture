resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "secure-net-site-oac"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_distribution" "main" {
  enabled     = true
  comment     = "secure-net edge"
  price_class = "PriceClass_100"
  web_acl_id  = aws_wafv2_web_acl.main.arn

  # Origin 1: the ALB in front of PeerTube
  origin {
    origin_id   = "alb"
    domain_name = data.terraform_remote_state.app.outputs.alb_dns_name

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only"
      origin_ssl_protocols   = ["TLSv1.2"]
      origin_read_timeout    = 60
    }
  }

  # Origin 2: the private S3 bucket
  origin {
    origin_id                = "s3-site"
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  # Everything goes to PeerTube, with no caching
  default_cache_behavior {
    target_origin_id         = "alb"
    viewer_protocol_policy   = "redirect-to-https"
    allowed_methods          = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods           = ["GET", "HEAD"]
    cache_policy_id          = data.aws_cloudfront_cache_policy.disabled.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer.id
    compress                 = true
  }

  # Only /site/* goes to S3, with caching
  ordered_cache_behavior {
    path_pattern           = "/site/*"
    target_origin_id       = "s3-site"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    cache_policy_id        = data.aws_cloudfront_cache_policy.optimized.id
    compress               = true
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = { Name = "secure-net-cdn" }
}

# PeerTube reads its public name from here when the server boots
resource "aws_ssm_parameter" "peertube_hostname" {
  name  = "/secure-net/peertube/hostname"
  type  = "String"
  value = aws_cloudfront_distribution.main.domain_name
}
