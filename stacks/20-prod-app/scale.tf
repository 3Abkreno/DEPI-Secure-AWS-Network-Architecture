# Scale-out web tier: 1 to 3 small servers behind the same ALB
locals {
  scale_init = file("${path.module}/scale-init.sh")
}
# The recipe for every new server
resource "aws_launch_template" "web" {
  name_prefix            = "secure-net-web-"
  image_id               = data.aws_ssm_parameter.al2023.value
  instance_type          = "t3.micro"
  vpc_security_group_ids = [local.net.app_sg_id]
  user_data              = base64encode(replace(local.scale_init, "\r\n", "\n"))
  iam_instance_profile {
    name = aws_iam_instance_profile.app.name
  }
  # CPU numbers every minute instead of every 5, so scaling reacts faster
  monitoring {
    enabled = true
  }
  metadata_options {
    http_tokens = "required"
  }
  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "secure-net-web" }
  }
}
# The list of web servers that the ALB sends requests to
resource "aws_lb_target_group" "web" {
  name                 = "secure-net-web-tg"
  port                 = 80
  protocol             = "HTTP"
  vpc_id               = local.net.prod_vpc_id
  deregistration_delay = 30
  health_check {
    path                = "/scale/"
    matcher             = "200"
    interval            = 15
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}
# Only /scale goes to the web tier. Everything else still goes to PeerTube.
resource "aws_lb_listener_rule" "web" {
  listener_arn = aws_lb_listener.http.arn
  priority     = 10
  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web.arn
  }
  condition {
    path_pattern {
      values = ["/scale", "/scale/*"]
    }
  }
}
# The manager: keeps between 1 and 3 servers, spread over two zones
resource "aws_autoscaling_group" "web" {
  name                      = "secure-net-web-asg"
  min_size                  = 1
  max_size                  = 3
  desired_capacity          = 1
  vpc_zone_identifier       = local.net.prod_app_subnet_ids
  target_group_arns         = [aws_lb_target_group.web.arn]
  health_check_type         = "ELB"
  health_check_grace_period = 180
  default_instance_warmup   = 60
  launch_template {
    id      = aws_launch_template.web.id
    version = "$Latest"
  }
  # Auto Scaling changes this number by itself, so Terraform must not reset it
  lifecycle {
    ignore_changes = [desired_capacity]
  }
}
# The rule: keep the average CPU of the group around 50%
resource "aws_autoscaling_policy" "web_cpu" {
  name                   = "keep-cpu-at-50"
  autoscaling_group_name = aws_autoscaling_group.web.name
  policy_type            = "TargetTrackingScaling"
  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = 50
  }
}
output "web_asg_name" {
  value = aws_autoscaling_group.web.name
}