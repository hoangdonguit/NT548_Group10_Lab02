variable "region" {
  description = "AWS region (Learner Lab chỉ cho us-east-1 hoặc us-west-2)"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Tiền tố đặt tên tài nguyên (tf = Terraform, cfn = CloudFormation)"
  type        = string
  default     = "tf-nt548"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  type    = string
  default = "10.0.2.0/24"
}

variable "availability_zone" {
  type    = string
  default = "us-east-1a"
}

variable "allowed_ssh_cidrs" {
  description = "Danh sách IP/CIDR được SSH vào Public EC2, vd [\"1.2.3.4/32\"] (KHÔNG dùng 0.0.0.0/0)"
  type        = list(string)

  validation {
    condition     = length(var.allowed_ssh_cidrs) > 0 && alltrue([for c in var.allowed_ssh_cidrs : can(cidrnetmask(c)) && c != "0.0.0.0/0"])
    error_message = "Mỗi phần tử phải là CIDR hợp lệ (vd 1.2.3.4/32) và không được là 0.0.0.0/0."
  }
}

variable "instance_type" {
  description = "Learner Lab chỉ cho nano/micro/small/medium/large"
  type        = string
  default     = "t3.micro"
}

variable "key_name" {
  description = "Key pair có sẵn của Learner Lab (us-east-1)"
  type        = string
  default     = "vockey"
}