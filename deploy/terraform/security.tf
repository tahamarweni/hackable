# web-sg: internet-facing. 80 open to all (attack surface), 22 for SSH access.
resource "aws_security_group" "web" {
  name        = "${var.project}-web-sg-${random_id.sfx.hex}"
  description = "cascade web box"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "http"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.http_cidr]
  }
  ingress {
    description = "ssh"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.ssh_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# (ci-worker now runs as a container on the web box's internal docker bridge,
#  so no separate security group is needed -- it's never exposed to the internet.)
