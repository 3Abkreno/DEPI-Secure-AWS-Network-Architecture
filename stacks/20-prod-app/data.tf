data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "secure-net-tfstate-091109216641"
    key    = "10-network/terraform.tfstate"
    region = "us-east-1"
  }
}
data "aws_caller_identity" "current" {}
# Latest Amazon Linux 2023 image
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}
locals {
  net = data.terraform_remote_state.network.outputs
}
