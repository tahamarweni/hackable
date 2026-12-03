# ============================ PUBLIC assets bucket (the misconfig) ==========
resource "aws_s3_bucket" "assets" {
  bucket        = local.assets_bucket
  force_destroy = true
}

# turn OFF block-public-access so the public policy can apply (the vuln)
resource "aws_s3_bucket_public_access_block" "assets" {
  bucket                  = aws_s3_bucket.assets.id
  block_public_acls       = false
  ignore_public_acls      = false
  block_public_policy     = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_policy" "assets_public" {
  bucket     = aws_s3_bucket.assets.id
  depends_on = [aws_s3_bucket_public_access_block.assets]
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "PublicListAndGet"
      Effect    = "Allow"
      Principal = "*"
      Action    = ["s3:GetObject", "s3:ListBucket"]
      Resource = [
        aws_s3_bucket.assets.arn,
        "${aws_s3_bucket.assets.arn}/*"
      ]
    }]
  })
}

# upload the static assets the website loads (css/js) with correct MIME types
locals {
  static_dir = "${path.module}/../../web/static"
  mime = {
    ".css" = "text/css"
    ".js"  = "application/javascript"
    ".png" = "image/png"
    ".svg" = "image/svg+xml"
  }
}

resource "aws_s3_object" "static" {
  for_each     = fileset(local.static_dir, "**")
  bucket       = aws_s3_bucket.assets.id
  key          = "static/${each.value}"
  source       = "${local.static_dir}/${each.value}"
  etag         = filemd5("${local.static_dir}/${each.value}")
  content_type = lookup(local.mime, regex("\\.[^.]+$", each.value), "application/octet-stream")
}

# a dev's leftover archive, dropped under a non-obvious prefix in the public bucket
resource "aws_s3_object" "backup" {
  bucket = aws_s3_bucket.assets.id
  key    = "internal/cascade-mirror-1.8.2-src.zip"
  source = data.archive_file.backup.output_path
  etag   = data.archive_file.backup.output_md5
}

# ============================ PRIVATE bucket (holds the ci-worker key) =======
resource "aws_s3_bucket" "private" {
  bucket        = local.private_bucket
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "private" {
  bucket                  = aws_s3_bucket.private.id
  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}
