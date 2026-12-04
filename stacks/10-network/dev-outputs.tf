output "dev_vpc_id" {
  value = aws_vpc.dev.id
}

output "dev_vpc_cidr" {
  value = aws_vpc.dev.cidr_block
}

output "dev_app_subnet_ids" {
  value = [aws_subnet.dev["app-a"].id, aws_subnet.dev["app-b"].id]
}

output "dev_tgw_subnet_ids" {
  value = [aws_subnet.dev["tgw-a"].id, aws_subnet.dev["tgw-b"].id]
}

output "dev_app_route_table_id" {
  value = aws_route_table.dev_app.id
}

output "dev_test_sg_id" {
  value = aws_security_group.dev_test.id
}
