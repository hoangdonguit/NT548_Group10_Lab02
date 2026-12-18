terraform {
  required_version = ">= 1.10"

  # State luu tren S3 (runner GitHub Actions la ephemeral). Cau hinh bucket truyen qua -backend-config.
  backend "s3" {}
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}
