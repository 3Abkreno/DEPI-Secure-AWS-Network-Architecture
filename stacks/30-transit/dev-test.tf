# A small server inside Dev, used only to run the isolation tests
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

data "aws_iam_policy_document" "dev_test_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "dev_test" {
  name               = "secure-net-dev-test-role"
  assume_role_policy = data.aws_iam_policy_document.dev_test_assume.json
}

# Lets us open a terminal on the server without SSH or keys
resource "aws_iam_role_policy_attachment" "dev_test_ssm" {
  role       = aws_iam_role.dev_test.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "dev_test" {
  name = "secure-net-dev-test-profile"
  role = aws_iam_role.dev_test.name
}

resource "aws_instance" "dev_test" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = "t3.micro"
  subnet_id              = local.net.dev_app_subnet_ids[0]
  vpc_security_group_ids = [local.net.dev_test_sg_id]
  iam_instance_profile   = aws_iam_instance_profile.dev_test.name

  metadata_options {
    http_tokens = "required"
  }

  tags = { Name = "secure-net-dev-test" }

  depends_on = [aws_route.dev_app_default]
}

output "dev_test_instance_id" {
  value = aws_instance.dev_test.id
}
