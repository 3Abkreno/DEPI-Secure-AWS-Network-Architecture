# Reads the Transit Gateway that Ahmed built in 30-transit
data "terraform_remote_state" "transit" {
  backend = "s3"
  config = {
    bucket = "secure-net-tfstate-091109216641"
    key    = "30-transit/terraform.tfstate"
    region = "us-east-1"
  }
}
locals {
  tgw = data.terraform_remote_state.transit.outputs
}
# Plugs the Inspection VPC into the Transit Gateway
resource "aws_ec2_transit_gateway_vpc_attachment" "inspection" {
  transit_gateway_id = local.tgw.tgw_id
  vpc_id             = aws_vpc.inspection.id
  subnet_ids = [
    aws_subnet.inspection["tgw-a"].id,
    aws_subnet.inspection["tgw-b"].id,
  ]
  # Keeps both directions of a connection on the same path
  appliance_mode_support                          = "enable"
  transit_gateway_default_route_table_association = false
  transit_gateway_default_route_table_propagation = false
  tags                                            = { Name = "att-inspection" }
}
locals {
  att_inspection_id = aws_ec2_transit_gateway_vpc_attachment.inspection.id
}
# Traffic that arrives FROM the firewall uses rt-inspection (knows Prod)
resource "aws_ec2_transit_gateway_route_table_association" "inspection" {
  transit_gateway_attachment_id  = local.att_inspection_id
  transit_gateway_route_table_id = local.tgw.rt_inspection_id
}
# Traffic that arrives FROM Prod is sent to the firewall
resource "aws_ec2_transit_gateway_route" "spoke_default" {
  destination_cidr_block         = "0.0.0.0/0"
  transit_gateway_attachment_id  = local.att_inspection_id
  transit_gateway_route_table_id = local.tgw.rt_spoke_id
}
# The firewall sends replies for Prod back to the Transit Gateway
resource "aws_route" "internal_to_prod" {
  route_table_id         = aws_route_table.inspection_internal.id
  destination_cidr_block = "10.10.0.0/16"
  transit_gateway_id     = local.tgw.tgw_id
  depends_on             = [aws_ec2_transit_gateway_vpc_attachment.inspection]
}