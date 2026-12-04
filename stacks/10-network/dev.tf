# Dev network: a second environment that must stay isolated from Prod
locals {
  dev_subnets = {
    "app-a" = { cidr = "10.20.10.0/24", az = "us-east-1a" }
    "app-b" = { cidr = "10.20.11.0/24", az = "us-east-1b" }
    "tgw-a" = { cidr = "10.20.255.0/28", az = "us-east-1a" }
    "tgw-b" = { cidr = "10.20.255.16/28", az = "us-east-1b" }
  }
}

resource "aws_vpc" "dev" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "dev-vpc" }
}

resource "aws_subnet" "dev" {
  for_each = local.dev_subnets

  vpc_id            = aws_vpc.dev.id
  cidr_block        = each.value.cidr
  availability_zone = each.value.az

  tags = { Name = "dev-${each.key}" }
}

# One route table for the two app subnets.
# Its default route to the Transit Gateway is added by 30-transit.
resource "aws_route_table" "dev_app" {
  vpc_id = aws_vpc.dev.id

  tags = { Name = "dev-app-rt" }
}

resource "aws_route_table_association" "dev_app" {
  for_each = toset(["app-a", "app-b"])

  subnet_id      = aws_subnet.dev[each.key].id
  route_table_id = aws_route_table.dev_app.id
}

# Security group for the Dev test server
resource "aws_security_group" "dev_test" {
  name        = "dev-test-sg"
  description = "Dev test server"
  vpc_id      = aws_vpc.dev.id

  tags = { Name = "dev-test-sg" }
}

resource "aws_vpc_security_group_egress_rule" "dev_https_out" {
  security_group_id = aws_security_group.dev_test.id
  description       = "HTTPS to the internet through the firewall"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

# Lets the test packet leave Dev, so the firewall is the one that blocks it
resource "aws_vpc_security_group_egress_rule" "dev_http_to_prod" {
  security_group_id = aws_security_group.dev_test.id
  description       = "Isolation test towards Prod"
  cidr_ipv4         = "10.10.0.0/16"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}
