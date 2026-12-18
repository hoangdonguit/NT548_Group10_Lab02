data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "availability-zone"
    values = ["${var.region}a"]
  }
}

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Dong goi thu muc jenkins/ (Dockerfile, compose, casc, scripts) vao user-data
data "archive_file" "cicd" {
  type        = "zip"
  source_dir  = "${path.module}/.."
  output_path = "${path.module}/cicd.zip"
  excludes    = ["infra", "infra/.terraform", "infra/cicd.zip"]
}

resource "aws_security_group" "cicd" {
  name        = "nt548-lab02-cicd-sg"
  description = "Jenkins SonarQube k3s app"
  vpc_id      = data.aws_vpc.default.id

  dynamic "ingress" {
    for_each = {
      ssh     = 22
      jenkins = 8080
      sonar   = 9000
      app     = 30080
    }
    content {
      description = ingress.key
      from_port   = ingress.value
      to_port     = ingress.value
      protocol    = "tcp"
      cidr_blocks = var.allowed_cidrs
    }
  }

  egress {
    description = "Ra Internet"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "nt548-lab02-cicd-sg" }
}

resource "aws_instance" "cicd" {
  ami                         = data.aws_ssm_parameter.al2023.value
  instance_type               = var.instance_type
  subnet_id                   = data.aws_subnets.default.ids[0]
  vpc_security_group_ids      = [aws_security_group.cicd.id]
  key_name                    = var.key_name
  associate_public_ip_address = true

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_size = 40
    volume_type = "gp3"
    encrypted   = true
  }

  user_data_base64 = base64gzip(<<-EOT
    #!/bin/bash
    set -x
    dnf install -y unzip
    mkdir -p /opt/cicd
    echo '${data.archive_file.cicd.output_base64sha256}' > /opt/cicd/.zip.sha
    echo '${filebase64(data.archive_file.cicd.output_path)}' | base64 -d > /tmp/cicd.zip
    unzip -o /tmp/cicd.zip -d /opt/cicd
    cat > /opt/cicd/bootstrap.env <<'ENV'
    REPO_URL=${var.repo_url}
    JENKINS_ADMIN_PASSWORD=${var.jenkins_admin_password}
    SONAR_ADMIN_PASSWORD=${var.sonar_admin_password}
    ENV
    chmod +x /opt/cicd/scripts/bootstrap.sh
    nohup /opt/cicd/scripts/bootstrap.sh > /var/log/cicd-bootstrap.out 2>&1 &
  EOT
  )

  tags = {
    Name    = "nt548-lab02-cicd"
    Project = "NT548-Lab02"
  }
}
