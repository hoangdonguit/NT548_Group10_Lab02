variable "region" {
  type    = string
  default = "us-east-1"
}

variable "allowed_cidrs" {
  description = "CIDR duoc truy cap SSH/Jenkins/SonarQube/app (KHONG dung 0.0.0.0/0)"
  type        = list(string)
}

variable "repo_url" {
  description = "URL repo GitHub (public) Jenkins se checkout"
  type        = string
  default     = "https://github.com/hoangdonguit/NT548_Group10_Lab02.git"
}

variable "instance_type" {
  description = "t3.large (8 GB RAM) de chay Jenkins + SonarQube + k3s"
  type        = string
  default     = "t3.large"
}

variable "key_name" {
  type    = string
  default = "vockey"
}

variable "jenkins_admin_password" {
  type      = string
  default   = "Nt548Lab02Admin"
  sensitive = true
}

variable "sonar_admin_password" {
  type      = string
  default   = "Nt548Lab02Sonar#1"
  sensitive = true
}
