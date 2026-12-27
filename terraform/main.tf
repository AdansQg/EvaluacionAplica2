provider "aws" {
  region                      = var.aws_region
  access_key                  = "test"
  secret_key                  = "test"
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true
  s3_use_path_style           = true

  endpoints {
    apigateway = var.floci_endpoint
    dynamodb   = var.floci_endpoint
    iam        = var.floci_endpoint
    lambda     = var.floci_endpoint
    sts        = var.floci_endpoint
  }
}

data "archive_file" "lambda" {
  type        = "zip"
  source_file = "${path.module}/../lambda/app.py"
  output_path = "${path.module}/lambda.zip"
}

resource "aws_dynamodb_table" "prestamos" {
  name         = var.table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "id"

  attribute {
    name = "id"
    type = "S"
  }
}

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda" {
  name               = "ea2-prestamos-lambda-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

data "aws_iam_policy_document" "lambda_least_privilege" {
  statement {
    actions   = ["dynamodb:GetItem", "dynamodb:PutItem"]
    resources = [aws_dynamodb_table.prestamos.arn]
  }

  statement {
    actions   = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["arn:aws:logs:*:*:*"]
  }
}

resource "aws_iam_role_policy" "lambda" {
  name   = "ea2-prestamos-minimum-access"
  role   = aws_iam_role.lambda.id
  policy = data.aws_iam_policy_document.lambda_least_privilege.json
}

resource "aws_lambda_function" "prestamos" {
  function_name    = var.lambda_name
  role             = aws_iam_role.lambda.arn
  handler          = "app.handler"
  runtime          = "python3.12"
  filename         = data.archive_file.lambda.output_path
  source_code_hash = data.archive_file.lambda.output_base64sha256
  timeout          = 10

  environment {
    variables = {
      TABLE_NAME   = aws_dynamodb_table.prestamos.name
      DDB_ENDPOINT = "http://localhost.localstack.cloud:4566"
      AWS_REGION   = var.aws_region
    }
  }

  depends_on = [aws_iam_role_policy.lambda]
}

resource "aws_api_gateway_rest_api" "prestamos" {
  name = "ea2-prestamos-api"
}

locals {
  lambda_uri = "arn:aws:apigateway:${var.aws_region}:lambda:path/2015-03-31/functions/${aws_lambda_function.prestamos.arn}/invocations"
}

resource "aws_api_gateway_resource" "health" {
  rest_api_id = aws_api_gateway_rest_api.prestamos.id
  parent_id   = aws_api_gateway_rest_api.prestamos.root_resource_id
  path_part   = "health"
}

resource "aws_api_gateway_resource" "prestamos" {
  rest_api_id = aws_api_gateway_rest_api.prestamos.id
  parent_id   = aws_api_gateway_rest_api.prestamos.root_resource_id
  path_part   = "prestamos"
}

resource "aws_api_gateway_resource" "prestamo_id" {
  rest_api_id = aws_api_gateway_rest_api.prestamos.id
  parent_id   = aws_api_gateway_resource.prestamos.id
  path_part   = "{id}"
}

resource "aws_api_gateway_method" "health_get" {
  rest_api_id   = aws_api_gateway_rest_api.prestamos.id
  resource_id   = aws_api_gateway_resource.health.id
  http_method   = "GET"
  authorization = "NONE"
}

resource "aws_api_gateway_method" "prestamos_post" {
  rest_api_id   = aws_api_gateway_rest_api.prestamos.id
  resource_id   = aws_api_gateway_resource.prestamos.id
  http_method   = "POST"
  authorization = "NONE"
}

resource "aws_api_gateway_method" "prestamo_get" {
  rest_api_id   = aws_api_gateway_rest_api.prestamos.id
  resource_id   = aws_api_gateway_resource.prestamo_id.id
  http_method   = "GET"
  authorization = "NONE"

  request_parameters = {
    "method.request.path.id" = true
  }
}

resource "aws_api_gateway_integration" "health_get" {
  rest_api_id             = aws_api_gateway_rest_api.prestamos.id
  resource_id             = aws_api_gateway_resource.health.id
  http_method             = aws_api_gateway_method.health_get.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = local.lambda_uri
}

resource "aws_api_gateway_integration" "prestamos_post" {
  rest_api_id             = aws_api_gateway_rest_api.prestamos.id
  resource_id             = aws_api_gateway_resource.prestamos.id
  http_method             = aws_api_gateway_method.prestamos_post.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = local.lambda_uri
}

resource "aws_api_gateway_integration" "prestamo_get" {
  rest_api_id             = aws_api_gateway_rest_api.prestamos.id
  resource_id             = aws_api_gateway_resource.prestamo_id.id
  http_method             = aws_api_gateway_method.prestamo_get.http_method
  integration_http_method = "POST"
  type                    = "AWS_PROXY"
  uri                     = local.lambda_uri
}

resource "aws_lambda_permission" "api" {
  statement_id  = "AllowApiGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.prestamos.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.prestamos.execution_arn}/*/*"
}

resource "aws_api_gateway_deployment" "dev" {
  rest_api_id = aws_api_gateway_rest_api.prestamos.id

  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_resource.health.id,
      aws_api_gateway_resource.prestamos.id,
      aws_api_gateway_resource.prestamo_id.id,
      aws_api_gateway_integration.health_get.id,
      aws_api_gateway_integration.prestamos_post.id,
      aws_api_gateway_integration.prestamo_get.id,
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_integration.health_get,
    aws_api_gateway_integration.prestamos_post,
    aws_api_gateway_integration.prestamo_get,
  ]
}

resource "aws_api_gateway_stage" "dev" {
  rest_api_id   = aws_api_gateway_rest_api.prestamos.id
  deployment_id = aws_api_gateway_deployment.dev.id
  stage_name    = "dev"
}
