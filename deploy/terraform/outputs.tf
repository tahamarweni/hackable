output "web_url" {
  value = "http://${aws_instance.web.public_ip}/"
}

output "web_public_ip" {
  value = aws_instance.web.public_ip
}

output "ci_worker_hint" {
  value = "ci-worker runs as a container on the web box (internal docker bridge, ~172.17.0.2, alias ci-worker.internal). Reachable only after RCE on the web box."
}

output "assets_bucket" {
  value = aws_s3_bucket.assets.bucket
}

output "assets_base_url" {
  value = local.assets_base
}

output "private_bucket" {
  value = aws_s3_bucket.private.bucket
}

output "admin_key_file" {
  value = local_file.admin_pem.filename
}

output "cheat_sheet" {
  description = "quick reference for running the demo"
  value = <<-EOT

    ── Cascade Mirror lab is up ───────────────────────────────
    Website         : http://${aws_instance.web.public_ip}/
    Admin login     : j.okafor / letmein123
    Public bucket   : ${aws_s3_bucket.assets.bucket}  (try: aws s3 ls --no-sign-request s3://${aws_s3_bucket.assets.bucket})
    Private bucket  : ${aws_s3_bucket.private.bucket}  (reachable only via the web box IMDS role)
    ci-worker (int) : container on web box @ ~172.17.0.2 / ci-worker.internal (pivot via RCE)
    SSH (you)       : ssh -i ${local_file.admin_pem.filename} ubuntu@${aws_instance.web.public_ip}
    Teardown        : terraform destroy
    ───────────────────────────────────────────────────────────
  EOT
}
