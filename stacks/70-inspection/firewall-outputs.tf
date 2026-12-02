output "firewall_instance_id" {
  value = aws_instance.firewall.id
}
output "firewall_public_ip" {
  value = aws_eip.fw.public_ip
}
output "firewall_internal_eni_id" {
  value = aws_network_interface.fw_internal.id
}