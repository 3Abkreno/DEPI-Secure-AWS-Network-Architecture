# Outside card: nothing may start a connection towards the firewall
resource "aws_security_group" "fw_external" {
  name        = "secure-net-fw-external"
  description = "Firewall outside interface"
  vpc_id      = aws_vpc.inspection.id
  tags        = { Name = "secure-net-fw-external" }
}
resource "aws_vpc_security_group_egress_rule" "fw_external_out" {
  security_group_id = aws_security_group.fw_external.id
  description       = "Firewall to the internet"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
# Inside card: accepts traffic that comes from Prod only
resource "aws_security_group" "fw_internal" {
  name        = "secure-net-fw-internal"
  description = "Firewall inside interface"
  vpc_id      = aws_vpc.inspection.id
  tags        = { Name = "secure-net-fw-internal" }
}
resource "aws_vpc_security_group_ingress_rule" "fw_internal_from_prod" {
  security_group_id = aws_security_group.fw_internal.id
  description       = "Traffic from Prod, filtered later by nftables"
  cidr_ipv4         = "10.10.0.0/16"
  ip_protocol       = "-1"
}
resource "aws_vpc_security_group_egress_rule" "fw_internal_out" {
  security_group_id = aws_security_group.fw_internal.id
  description       = "Replies back to Prod"
  cidr_ipv4         = "10.10.0.0/16"
  ip_protocol       = "-1"
}