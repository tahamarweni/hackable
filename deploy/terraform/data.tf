# Discover the default VPC / subnet and the latest Ubuntu 22.04 AMI.
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
  filter {
    name   = "default-for-az"
    values = ["true"]
  }
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
  filter {
    name   = "state"
    values = ["available"]
  }
}

resource "random_id" "sfx" {
  byte_length = 2
}

locals {
  subnet_id    = sort(data.aws_subnets.default.ids)[0]
  assets_bucket = "${var.project}-assets-${random_id.sfx.hex}"
  private_bucket = "${var.project}-private-${random_id.sfx.hex}"
  # NOTE: /static suffix -> templates reference {{assets_base}}/css/... which must
  # resolve to the S3 objects uploaded under static/css/... etc.
  assets_base   = "https://${local.assets_bucket}.s3.${var.aws_region}.amazonaws.com/static"
}
