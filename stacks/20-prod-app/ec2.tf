locals {
  init_script = file("${path.module}/peertube-init.sh")
}
resource "aws_instance" "app" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  subnet_id              = local.net.prod_app_subnet_ids[0]
  vpc_security_group_ids = [local.net.app_sg_id]
  iam_instance_profile   = aws_iam_instance_profile.app.name
  # replace() removes Windows line endings so the script runs on Linux
  user_data                   = replace(local.init_script, "\r\n", "\n")
  user_data_replace_on_change = true
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }
  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }
  tags = { Name = "secure-net-peertube" }
}
