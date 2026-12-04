# Lets the firewall accept traffic that comes from Dev
resource "aws_vpc_security_group_ingress_rule" "fw_internal_from_dev" {
  security_group_id = aws_security_group.fw_internal.id
  description       = "Traffic from Dev, filtered later by nftables"
  cidr_ipv4         = "10.20.0.0/16"
  ip_protocol       = "-1"
}

resource "aws_vpc_security_group_egress_rule" "fw_internal_to_dev" {
  security_group_id = aws_security_group.fw_internal.id
  description       = "Replies back to Dev"
  cidr_ipv4         = "10.20.0.0/16"
  ip_protocol       = "-1"
}

# The firewall sends replies for Dev back to the Transit Gateway
resource "aws_route" "internal_to_dev" {
  route_table_id         = aws_route_table.inspection_internal.id
  destination_cidr_block = "10.20.0.0/16"
  transit_gateway_id     = local.tgw.tgw_id

  depends_on = [aws_ec2_transit_gateway_vpc_attachment.inspection]
}
