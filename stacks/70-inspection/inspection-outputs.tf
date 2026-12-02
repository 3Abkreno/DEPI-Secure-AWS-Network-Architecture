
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
