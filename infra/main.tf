terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.0" }
    archive = { source = "hashicorp/archive", version = "~> 2.4" }
  }
}
provider "aws" { region = "us-east-1" }
variable "domain" { default = "rithish.co.in" }
variable "zone_id" { type = string }
variable "github_repo" { default = "dugutarithish/rithish-portfolio" }
variable "github_oidc_arn" { type = string }
data "aws_caller_identity" "current" {}
locals { origin = "https://${var.domain}" }
resource "aws_s3_bucket" "site" { bucket = "rithish-portfolio-${data.aws_caller_identity.current.account_id}" }
resource "aws_s3_bucket_public_access_block" "site" {
  bucket = aws_s3_bucket.site.id
  block_public_acls = true
  block_public_policy = true
  ignore_public_acls = true
  restrict_public_buckets = true
}
resource "aws_cloudfront_origin_access_control" "site" {
  name = "rithish-portfolio"
  origin_access_control_origin_type = "s3"
  signing_behavior = "always"
  signing_protocol = "sigv4"
}
resource "aws_acm_certificate" "site" {
  domain_name = var.domain
  validation_method = "DNS"
  lifecycle { create_before_destroy = true }
}
resource "aws_route53_record" "validation" {
  for_each = { for d in aws_acm_certificate.site.domain_validation_options : d.domain_name => d }
  zone_id = var.zone_id
  name = each.value.resource_record_name
  type = each.value.resource_record_type
  records = [each.value.resource_record_value]
  ttl = 60
}
resource "aws_acm_certificate_validation" "site" {
  certificate_arn = aws_acm_certificate.site.arn
  validation_record_fqdns = [for r in aws_route53_record.validation : r.fqdn]
}
resource "aws_cloudfront_distribution" "site" {
  enabled = true
  default_root_object = "index.html"
  aliases = [var.domain]
  origin {
    domain_name = aws_s3_bucket.site.bucket_regional_domain_name
    origin_id = "site"
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }
  default_cache_behavior {
    target_origin_id = "site"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods = ["GET", "HEAD"]
    cached_methods = ["GET", "HEAD"]
    cache_policy_id = "658327ea-f89d-4fab-a63d-7e88639e58f6"
    response_headers_policy_id = "67f7725c-6f97-4210-82d7-5512b31e9d03"
  }
  restrictions {
    geo_restriction { restriction_type = "none" }
  }
  viewer_certificate {
    acm_certificate_arn = aws_acm_certificate_validation.site.certificate_arn
    ssl_support_method = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }
}
resource "aws_s3_bucket_policy" "site" {
  bucket = aws_s3_bucket.site.id
  policy = jsonencode({Version="2012-10-17",Statement=[{Effect="Allow",Principal={Service="cloudfront.amazonaws.com"},Action="s3:GetObject",Resource="${aws_s3_bucket.site.arn}/*",Condition={StringEquals={"AWS:SourceArn"=aws_cloudfront_distribution.site.arn}}}]})
}
resource "aws_route53_record" "site" {
  zone_id = var.zone_id
  name = var.domain
  type = "A"
  alias {
    name = aws_cloudfront_distribution.site.domain_name
    zone_id = aws_cloudfront_distribution.site.hosted_zone_id
    evaluate_target_health = false
  }
}
resource "aws_dynamodb_table" "content" {
  name = "rithish-portfolio-content"
  billing_mode = "PAY_PER_REQUEST"
  hash_key = "id"
  attribute {
    name = "id"
    type = "S"
  }
  point_in_time_recovery { enabled = true }
}
resource "aws_cognito_user_pool" "admin" {
  name = "rithish-portfolio-admin"
  admin_create_user_config { allow_admin_create_user_only = true }
  mfa_configuration = "ON"
  software_token_mfa_configuration { enabled = true }
}
resource "aws_cognito_user_group" "admins" {
  name = "admins"
  user_pool_id = aws_cognito_user_pool.admin.id
}
resource "aws_cognito_user_pool_domain" "admin" {
  domain = "rithish-portfolio-${data.aws_caller_identity.current.account_id}"
  user_pool_id = aws_cognito_user_pool.admin.id
}
resource "aws_cognito_user_pool_client" "admin" {
  name = "portfolio-browser"
  user_pool_id = aws_cognito_user_pool.admin.id
  generate_secret = false
  allowed_oauth_flows_user_pool_client = true
  allowed_oauth_flows = ["code"]
  allowed_oauth_scopes = ["openid"]
  supported_identity_providers = ["COGNITO"]
  callback_urls = ["${local.origin}/admin.html"]
  logout_urls = ["${local.origin}/admin.html"]
  prevent_user_existence_errors = "ENABLED"
}
resource "aws_iam_role" "lambda" {
  name = "rithish-portfolio-lambda"
  assume_role_policy = jsonencode({Version="2012-10-17",Statement=[{Effect="Allow",Principal={Service="lambda.amazonaws.com"},Action="sts:AssumeRole"}]})
}
resource "aws_iam_role_policy_attachment" "logs" {
  role = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}
resource "aws_iam_role_policy" "table" {
  role = aws_iam_role.lambda.id
  policy = jsonencode({Version="2012-10-17",Statement=[{Effect="Allow",Action=["dynamodb:GetItem","dynamodb:PutItem"],Resource=aws_dynamodb_table.content.arn}]})
}
data "archive_file" "lambda" {
  type = "zip"
  source_file = "${path.module}/../backend/handler.py"
  output_path = "${path.module}/lambda.zip"
}
resource "aws_lambda_function" "content" {
  function_name = "rithish-portfolio-content"
  role = aws_iam_role.lambda.arn
  runtime = "python3.12"
  handler = "handler.handler"
  filename = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256
  timeout = 10
  environment { variables = { TABLE = aws_dynamodb_table.content.name } }
}
resource "aws_apigatewayv2_api" "content" {
  name = "rithish-portfolio"
  protocol_type = "HTTP"
  cors_configuration {
    allow_origins = [local.origin]
    allow_methods = ["GET","PUT","OPTIONS"]
    allow_headers = ["authorization","content-type"]
  }
}
resource "aws_apigatewayv2_authorizer" "admin" {
  api_id = aws_apigatewayv2_api.content.id
  name = "cognito"
  authorizer_type = "JWT"
  identity_sources = ["$request.header.Authorization"]
  jwt_configuration {
    audience = [aws_cognito_user_pool_client.admin.id]
    issuer = "https://${aws_cognito_user_pool.admin.endpoint}"
  }
}
resource "aws_apigatewayv2_integration" "content" {
  api_id = aws_apigatewayv2_api.content.id
  integration_type = "AWS_PROXY"
  integration_uri = aws_lambda_function.content.invoke_arn
  payload_format_version = "2.0"
}
resource "aws_apigatewayv2_route" "read" {
  api_id = aws_apigatewayv2_api.content.id
  route_key = "GET /content"
  target = "integrations/${aws_apigatewayv2_integration.content.id}"
}
resource "aws_apigatewayv2_route" "write" {
  api_id = aws_apigatewayv2_api.content.id
  route_key = "PUT /content"
  target = "integrations/${aws_apigatewayv2_integration.content.id}"
  authorization_type = "JWT"
  authorizer_id = aws_apigatewayv2_authorizer.admin.id
}
resource "aws_apigatewayv2_stage" "default" {
  api_id = aws_apigatewayv2_api.content.id
  name = "$default"
  auto_deploy = true
  default_route_settings {
    throttling_burst_limit = 20
    throttling_rate_limit = 10
  }
}
resource "aws_lambda_permission" "api" {
  statement_id = "AllowAPI"
  action = "lambda:InvokeFunction"
  function_name = aws_lambda_function.content.function_name
  principal = "apigateway.amazonaws.com"
  source_arn = "${aws_apigatewayv2_api.content.execution_arn}/*/*/content"
}
resource "aws_iam_role" "deploy" {
  name = "rithish-portfolio-github"
  assume_role_policy = jsonencode({Version="2012-10-17",Statement=[{Effect="Allow",Principal={Federated=var.github_oidc_arn},Action="sts:AssumeRoleWithWebIdentity",Condition={StringEquals={"token.actions.githubusercontent.com:aud"="sts.amazonaws.com","token.actions.githubusercontent.com:sub"="repo:${var.github_repo}:ref:refs/heads/main"}}}]})
}
resource "aws_iam_role_policy" "deploy" {
  role = aws_iam_role.deploy.id
  policy = jsonencode({Version="2012-10-17",Statement=[{Effect="Allow",Action=["s3:ListBucket"],Resource=aws_s3_bucket.site.arn},{Effect="Allow",Action=["s3:GetObject","s3:PutObject","s3:DeleteObject"],Resource="${aws_s3_bucket.site.arn}/*"},{Effect="Allow",Action="cloudfront:CreateInvalidation",Resource=aws_cloudfront_distribution.site.arn}]})
}
output "bucket" { value = aws_s3_bucket.site.id }
output "distribution" { value = aws_cloudfront_distribution.site.id }
output "deploy_role" { value = aws_iam_role.deploy.arn }
output "pool_id" { value = aws_cognito_user_pool.admin.id }
output "config" { value = {api=aws_apigatewayv2_api.content.api_endpoint,cognitoDomain="https://${aws_cognito_user_pool_domain.admin.domain}.auth.us-east-1.amazoncognito.com",clientId=aws_cognito_user_pool_client.admin.id,redirectUri="${local.origin}/admin.html"} }
