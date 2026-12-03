data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}
resource "aws_iam_role" "app" {
  name               = "secure-net-app-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}
# Lets us open a terminal on the server without SSH or keys
resource "aws_iam_role_policy_attachment" "app_ssm" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}
locals {
  account_id = data.aws_caller_identity.current.account_id
  param_arn  = "arn:aws:ssm:us-east-1:${local.account_id}:parameter"
}
# Lets the server read the site name that 50-edge writes
data "aws_iam_policy_document" "app_params" {
  statement {
    actions   = ["ssm:GetParameter"]
    resources = ["${local.param_arn}/secure-net/peertube/*"]
  }
}
resource "aws_iam_role_policy" "app_params" {
  name   = "read-peertube-params"
  role   = aws_iam_role.app.id
  policy = data.aws_iam_policy_document.app_params.json
}
resource "aws_iam_instance_profile" "app" {
  name = "secure-net-app-profile"
  role = aws_iam_role.app.name
}
