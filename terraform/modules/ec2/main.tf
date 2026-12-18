# AMI Amazon Linux 2023 mới nhất (Quick Start AMI - được Learner Lab hỗ trợ)
data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_instance" "public" {
  #checkov:skip=CKV_AWS_88:Day la bastion/public host, bat buoc co public IP de SSH tu ngoai
  #checkov:skip=CKV2_AWS_41:Learner Lab khong cho tao IAM role/instance profile moi
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = var.instance_type
  subnet_id                   = var.public_subnet_id
  vpc_security_group_ids      = [var.public_sg_id]
  key_name                    = var.key_name
  monitoring                  = true
  ebs_optimized               = true
  associate_public_ip_address = true

  metadata_options {
    http_tokens = "required" # IMDSv2
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
    volume_size = 8
  }

  tags = merge(var.tags, { Name = "${var.name}-public-ec2" })
}

resource "aws_instance" "private" {
  #checkov:skip=CKV2_AWS_41:Learner Lab khong cho tao IAM role/instance profile moi
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = var.instance_type
  subnet_id                   = var.private_subnet_id
  vpc_security_group_ids      = [var.private_sg_id]
  key_name                    = var.key_name
  monitoring                  = true
  ebs_optimized               = true
  associate_public_ip_address = false

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
    volume_size = 8
  }

  tags = merge(var.tags, { Name = "${var.name}-private-ec2" })
}
