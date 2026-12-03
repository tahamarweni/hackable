variable "aws_profile" {
  description = "AWS CLI profile to deploy with"
  type        = string
  default     = "lighthouse"
}

variable "aws_region" {
  type    = string
  default = "eu-north-1"
}

variable "project" {
  type    = string
  default = "cascade-mirror"
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

# Where YOU admin from. Locks SSH(22) to the web box and HTTP stays open to all.
# Leave 0.0.0.0/0 so classmates can attack from anywhere; tighten if you prefer.
variable "ssh_cidr" {
  description = "CIDR allowed to reach the web box on 22 (your attack machine / class)"
  type        = string
  default     = "0.0.0.0/0"
}

variable "http_cidr" {
  type    = string
  default = "0.0.0.0/0"
}

variable "root_flag" {
  type    = string
  default = "TMLH{r00t_0n_ci_w0rker_privesc_complete}"
}

variable "user_flag" {
  type    = string
  default = "TMLH{www_data_rce_on_cascade_web}"
}
