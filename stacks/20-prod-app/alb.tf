resource "aws_lb" "app" {
  name               = "secure-net-alb"
  load_balancer_type = "application"
  internal           = false
  subnets            = local.net.prod_public_subnet_ids
  security_groups    = [local.net.alb_sg_id]
  idle_timeout       = 120
}
resource "aws_lb_target_group" "app" {
  name     = "secure-net-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = local.net.prod_vpc_id
  health_check {
    path                = "/api/v1/ping"
    matcher             = "200"
    interval            = 30
    timeout             = 10
    healthy_threshold   = 2
    unhealthy_threshold = 5
  }
}
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}
resource "aws_lb_target_group_attachment" "app" {
  target_group_arn = aws_lb_target_group.app.arn
  target_id        = aws_instance.app.id
  port             = 80
}
