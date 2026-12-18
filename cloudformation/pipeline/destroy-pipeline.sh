#!/usr/bin/env bash
# Xoa stack ha tang do pipeline tao, lam rong bucket, xoa stack pipeline.
set -euo pipefail
REGION="${AWS_REGION:-us-east-1}"
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
aws cloudformation delete-stack --stack-name nt548-cfn-pipeline --region "$REGION"
aws cloudformation wait stack-delete-complete --stack-name nt548-cfn-pipeline --region "$REGION"
aws s3 rm "s3://nt548-lab02-pipeline-${ACCOUNT}-${REGION}" --recursive
aws cloudformation delete-stack --stack-name nt548-lab02-pipeline --region "$REGION"
aws cloudformation wait stack-delete-complete --stack-name nt548-lab02-pipeline --region "$REGION"
echo "Da xoa"
