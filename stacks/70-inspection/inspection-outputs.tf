
output "inspection_vpc_id" {
  value = aws_vpc.inspection.id
}

output "inspection_subnet_ids" {
  value = {
    for name, subnet in aws_subnet.inspection :
    name => subnet.id
  }
}

output "inspection_igw_id" {
  value = aws_internet_gateway.inspection.id
}
output "inspection_route_table_ids" {
  value = {
    external = aws_route_table.inspection_external.id
    internal = aws_route_table.inspection_internal.id
    tgw      = aws_route_table.inspection_tgw.id
  }
}