data "aws_iam_policy_document" "fw_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}
resource "aws_iam_role" "firewall" {
  name               = "secure-net-firewall-role"
  assume_role_policy = data.aws_iam_policy_document.fw_assume.json
}
# Lets us open a terminal on the firewall without SSH or keys
resource "aws_iam_role_policy_attachment" "firewall_ssm" {
  role       = aws_iam_role.firewall.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}
resource "aws_iam_instance_profile" "firewall" {
  name = "secure-net-firewall-profile"
  role = aws_iam_role.firewall.name
}
