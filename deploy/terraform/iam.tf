# Instance role for the web box -> lets stolen IMDS creds read the private bucket.
resource "aws_iam_role" "web" {
  name = "${var.project}-web-role-${random_id.sfx.hex}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "web_read_private" {
  name = "read-private-bucket"
  role = aws_iam_role.web.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject", "s3:ListBucket"]
      Resource = [aws_s3_bucket.private.arn, "${aws_s3_bucket.private.arn}/*"]
    }]
  })
}

resource "aws_iam_instance_profile" "web" {
  name = "${var.project}-web-profile-${random_id.sfx.hex}"
  role = aws_iam_role.web.name
}
