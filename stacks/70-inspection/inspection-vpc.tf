
locals {
  inspection_subnets = {
    tgw-a = {
      cidr = "10.200.0.0/28"
      az   = "us-east-1a"
    }
    tgw-b = {
      cidr = "10.200.0.16/28"
      az   = "us-east-1b"
    }
    internal = {
      cidr = "10.200.1.0/24"
      az   = "us-east-1a"
    }
    external = {
      cidr = "10.200.2.0/24"
      az   = "us-east-1a"
    }
  }
}

resource "aws_vpc" "inspection" {
  cidr_block           = "10.200.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "inspection-vpc"
  }
}

resource "aws_subnet" "inspection" {
  for_each = local.inspection_subnets

  vpc_id                  = aws_vpc.inspection.id
  cidr_block              = each.value.cidr
  availability_zone       = each.value.az
  map_public_ip_on_launch = false

  tags = {
    Name = "inspection-${each.key}"
  }
}

resource "aws_internet_gateway" "inspection" {
  vpc_id = aws_vpc.inspection.id

  tags = {
    Name = "inspection-igw"
  }
}

resource "aws_route_table" "inspection_external" {
  vpc_id = aws_vpc.inspection.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.inspection.id
  }

  tags = {
    Name = "inspection-external-rt"
  }
}

resource "aws_route_table" "inspection_internal" {
  vpc_id = aws_vpc.inspection.id

  tags = {
    Name = "inspection-internal-rt"
  }
}

resource "aws_route_table" "inspection_tgw" {
  vpc_id = aws_vpc.inspection.id

  tags = {
    Name = "inspection-tgw-rt"
  }
}

resource "aws_route_table_association" "inspection_external" {
  subnet_id      = aws_subnet.inspection["external"].id
  route_table_id = aws_route_table.inspection_external.id
}

resource "aws_route_table_association" "inspection_internal" {
  subnet_id      = aws_subnet.inspection["internal"].id
  route_table_id = aws_route_table.inspection_internal.id
}

resource "aws_route_table_association" "inspection_tgw" {
  for_each = {
    tgw-a = aws_subnet.inspection["tgw-a"].id
    tgw-b = aws_subnet.inspection["tgw-b"].id
  }

  subnet_id      = each.value
  route_table_id = aws_route_table.inspection_tgw.id
}
