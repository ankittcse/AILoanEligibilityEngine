terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

variable "region" {
  default = "ap-south-1"
}

variable "key_name" {
  type = string
}

variable "subnet_id" {
  description = "Existing public subnet with an internet gateway route"
  type        = string
}

variable "admin_ip" {
  description = "Single public IPv4 address of the Ansible controller"
  type        = string
  validation {
    condition     = can(cidrnetmask("${var.admin_ip}/32"))
    error_message = "Enter an IPv4 address without a prefix."
  }
}

provider "aws" {
  region = var.region
}

data "aws_subnet" "public" {
  id = var.subnet_id
}

data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

resource "aws_security_group" "loan" {
  name_prefix = "int333-loan-"
  vpc_id      = data.aws_subnet.public.vpc_id

  ingress {
    protocol    = "tcp"
    from_port   = 22
    to_port     = 22
    cidr_blocks = ["${var.admin_ip}/32"]
  }

  egress {
    protocol    = "-1"
    from_port   = 0
    to_port     = 0
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "loan" {
  ami                         = nonsensitive(data.aws_ssm_parameter.ubuntu.value)
  instance_type               = "t3.medium"
  subnet_id                   = var.subnet_id
  associate_public_ip_address = true
  key_name                    = var.key_name
  vpc_security_group_ids      = [aws_security_group.loan.id]

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_size = 20
    encrypted   = true
  }

  tags = { Name = "INT333-HomeLoanAI" }
}

output "public_ip" {
  value = aws_instance.loan.public_ip
}
