provider "aws" {
  region = var.region
}

locals {
  tags = {
    Project = "NT548-Lab02"
    Tool    = "Terraform"
  }
}

module "vpc" {
  source              = "./modules/vpc"
  name                = var.project_name
  vpc_cidr            = var.vpc_cidr
  public_subnet_cidr  = var.public_subnet_cidr
  private_subnet_cidr = var.private_subnet_cidr
  availability_zone   = var.availability_zone
  tags                = local.tags
}

module "nat_gateway" {
  source           = "./modules/nat-gateway"
  name             = var.project_name
  public_subnet_id = module.vpc.public_subnet_id
  igw_id           = module.vpc.igw_id
  tags             = local.tags
}

module "route_tables" {
  source            = "./modules/route-tables"
  name              = var.project_name
  vpc_id            = module.vpc.vpc_id
  igw_id            = module.vpc.igw_id
  nat_gateway_id    = module.nat_gateway.nat_gateway_id
  public_subnet_id  = module.vpc.public_subnet_id
  private_subnet_id = module.vpc.private_subnet_id
  tags              = local.tags
}

module "security_groups" {
  source            = "./modules/security-groups"
  name              = var.project_name
  vpc_id            = module.vpc.vpc_id
  allowed_ssh_cidrs = var.allowed_ssh_cidrs
  vpc_cidr          = var.vpc_cidr
  tags              = local.tags
}

module "ec2" {
  source            = "./modules/ec2"
  name              = var.project_name
  instance_type     = var.instance_type
  key_name          = var.key_name
  public_subnet_id  = module.vpc.public_subnet_id
  private_subnet_id = module.vpc.private_subnet_id
  public_sg_id      = module.security_groups.public_sg_id
  private_sg_id     = module.security_groups.private_sg_id
  tags              = local.tags

  # Private instance cần NAT + route để cài/cập nhật gói
  depends_on = [module.route_tables]
}
