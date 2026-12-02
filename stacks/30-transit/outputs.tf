output "tgw_id" {
  value = aws_ec2_transit_gateway.main.id
}

output "prod_attachment_id" {
  value = aws_ec2_transit_gateway_vpc_attachment.prod.id
}

output "rt_spoke_id" {
  value = aws_ec2_transit_gateway_route_table.spoke.id
}

output "rt_inspection_id" {
  value = aws_ec2_transit_gateway_route_table.inspection.id
}
