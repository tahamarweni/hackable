# --- admin keypair (you + Terraform provisioners use this) ------------------
resource "tls_private_key" "admin" {
  algorithm = "ED25519"
}

resource "aws_key_pair" "admin" {
  key_name   = "${var.project}-admin-${random_id.sfx.hex}"
  public_key = tls_private_key.admin.public_key_openssh
}

resource "local_file" "admin_pem" {
  content         = tls_private_key.admin.private_key_openssh
  filename        = "${path.module}/cascade-admin.pem"
  file_permission = "0600"
}

# --- deploy keypair (the ci-worker foothold key the attacker steals) --------
resource "tls_private_key" "deploy" {
  algorithm = "ED25519"
}

# private key goes into the PRIVATE bucket (reachable only via the web role)
resource "aws_s3_object" "deploy_key" {
  bucket  = aws_s3_bucket.private.id
  key     = "keys/ci-worker-deploy"
  content = tls_private_key.deploy.private_key_openssh
}

# keep a local copy so you can verify the pivot yourself
resource "local_file" "deploy_pem" {
  content         = tls_private_key.deploy.private_key_openssh
  filename        = "${path.module}/ci-worker-deploy.pem"
  file_permission = "0600"
}
