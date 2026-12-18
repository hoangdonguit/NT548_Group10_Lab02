#!/usr/bin/env bash
# Tao S3 bucket luu Terraform state (chay 1 lan moi tai khoan). Bucket duoc giu giua cac phien Learner Lab.
set -euo pipefail
REGION="${AWS_REGION:-us-east-1}"
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
BUCKET="nt548-lab02-tfstate-${ACCOUNT}"
if aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null; then
  echo "Bucket $BUCKET da ton tai"
else
  aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" >/dev/null
  aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
  aws s3api put-bucket-encryption --bucket "$BUCKET" --server-side-encryption-configuration \
    '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
  aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
  echo "Da tao bucket $BUCKET"
fi
cat > "$(dirname "$0")/../terraform/backend.hcl" <<EOT
bucket       = "$BUCKET"
key          = "lab02/terraform.tfstate"
region       = "$REGION"
use_lockfile = true
encrypt      = true
EOT
echo "Da ghi terraform/backend.hcl. Them GitHub Variable TF_STATE_BUCKET=$BUCKET"
