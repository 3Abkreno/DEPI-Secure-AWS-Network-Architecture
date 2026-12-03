output "cloudfront_domain_name" {
  value = aws_cloudfront_distribution.main.domain_name
}

output "cloudfront_distribution_id" {
  value = aws_cloudfront_distribution.main.id
}

output "site_url" {
  value = "https://${aws_cloudfront_distribution.main.domain_name}"
}

output "static_page_url" {
  value = "https://${aws_cloudfront_distribution.main.domain_name}/site/index.html"
}

output "site_bucket_name" {
  value = aws_s3_bucket.site.bucket
}
