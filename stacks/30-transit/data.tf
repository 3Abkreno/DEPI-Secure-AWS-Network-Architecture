data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "secure-net-tfstate-091109216641"
    key    = "10-network/terraform.tfstate"
    region = "us-east-1"
  }
}
