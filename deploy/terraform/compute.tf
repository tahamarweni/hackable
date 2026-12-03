# ============================ cascade-web (public, single box) ==============
# One t3.micro runs the vulnerable web app AND hosts the ci-worker container
# on the internal docker bridge (172.17.0.0/16). vCPU-quota friendly.
resource "aws_instance" "web" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = local.subnet_id
  vpc_security_group_ids      = [aws_security_group.web.id]
  key_name                    = aws_key_pair.admin.key_name
  iam_instance_profile        = aws_iam_instance_profile.web.name
  associate_public_ip_address = true

  # IMDSv1 left ENABLED on purpose (the pivot stage depends on it)
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "optional"
    http_put_response_hop_limit = 2
  }

  connection {
    type        = "ssh"
    host        = self.public_ip
    user        = "ubuntu"
    private_key = tls_private_key.admin.private_key_openssh
    timeout     = "6m"
  }

  # upload the web app (-> /home/ubuntu/web) and the ci-worker container build
  provisioner "file" {
    source      = "${path.module}/../../web"
    destination = "/home/ubuntu"
  }
  provisioner "file" {
    source      = "${path.module}/../../ci-worker"
    destination = "/home/ubuntu"
  }
  provisioner "file" {
    source      = "${path.module}/../setup-web.sh"
    destination = "/home/ubuntu/setup-web.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "cloud-init status --wait || true",
      # 1) deploy the vulnerable web app
      "sudo bash /home/ubuntu/setup-web.sh '${local.assets_base}' /home/ubuntu/web",
      "echo '${var.user_flag}' | sudo tee /opt/cascade/user.txt >/dev/null && sudo chmod 644 /opt/cascade/user.txt",
      # 2) install docker + build/run the internal ci-worker host
      "sudo apt-get install -y docker.io",
      "sudo systemctl enable --now docker",
      "sudo docker build -t ci-worker:latest /home/ubuntu/ci-worker",
      "sudo docker rm -f ci-worker 2>/dev/null || true",
      "sudo docker run -d --name ci-worker --restart unless-stopped -e DEPLOY_PUBKEY=\"${trimspace(tls_private_key.deploy.public_key_openssh)}\" -e ROOT_FLAG='${var.root_flag}' ci-worker:latest",
      # make the .env breadcrumb (CI_WORKER_HOST=ci-worker.internal) resolvable
      "CI_IP=$(sudo docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' ci-worker)",
      "echo \"$CI_IP ci-worker.internal\" | sudo tee -a /etc/hosts >/dev/null",
      "echo \"ci-worker container at $CI_IP\"",
    ]
  }

  tags = { Name = "cascade-web" }

  depends_on = [
    aws_s3_object.deploy_key,
    aws_s3_bucket_policy.assets_public,
    aws_iam_role_policy.web_read_private,
  ]
}
