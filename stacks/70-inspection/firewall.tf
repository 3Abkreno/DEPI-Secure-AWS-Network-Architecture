# Latest Ubuntu 24.04 image
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}
locals {
  fw_init_script = file("${path.module}/firewall-init.sh")
}
# Outside card, in the external subnet
resource "aws_network_interface" "fw_external" {
  subnet_id         = aws_subnet.inspection["external"].id
  security_groups   = [aws_security_group.fw_external.id]
  source_dest_check = false
  tags              = { Name = "fw-external" }
}
# Inside card, in the internal subnet, with a fixed address
resource "aws_network_interface" "fw_internal" {
  subnet_id         = aws_subnet.inspection["internal"].id
  private_ips       = ["10.200.1.10"]
  security_groups   = [aws_security_group.fw_internal.id]
  source_dest_check = false
  tags              = { Name = "fw-internal" }
}
# Public address of the firewall: all Prod traffic leaves with this IP
resource "aws_eip" "fw" {
  domain            = "vpc"
  network_interface = aws_network_interface.fw_external.id
  tags              = { Name = "secure-net-fw-eip" }
  # A public address needs the internet gateway to exist first
  depends_on = [aws_internet_gateway.inspection]
}
resource "aws_instance" "firewall" {
  ami                  = data.aws_ssm_parameter.ubuntu.value
  instance_type        = "t3.small"
  iam_instance_profile = aws_iam_instance_profile.firewall.name
  # replace() removes Windows line endings so the script runs on Linux
  user_data                   = replace(local.fw_init_script, "\r\n", "\n")
  user_data_replace_on_change = true
  network_interface {
    network_interface_id = aws_network_interface.fw_external.id
    device_index         = 0
  }
  network_interface {
    network_interface_id = aws_network_interface.fw_internal.id
    device_index         = 1
  }
  metadata_options {
    http_tokens = "required"
  }
  root_block_device {
    volume_size = 16
    volume_type = "gp3"
    encrypted   = true
  }
  tags       = { Name = "secure-net-firewall" }
  depends_on = [aws_eip.fw]
}
# Anything the Transit Gateway drops in this VPC goes to the firewall
resource "aws_route" "tgw_subnets_to_firewall" {
  route_table_id         = aws_route_table.inspection_tgw.id
  destination_cidr_block = "0.0.0.0/0"
  network_interface_id   = aws_network_interface.fw_internal.id
}