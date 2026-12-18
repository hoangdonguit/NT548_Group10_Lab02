#!/usr/bin/env bash
# Triển khai CloudFormation (nested stacks). Dùng: ./deploy.sh <IP/32>   vd: ./deploy.sh 1.2.3.4/32
set -euo pipefail
cd "$(dirname "$0")"
MY_IP="${1:?Thieu tham so IP, vd: ./deploy.sh 14.169.0.0/16 113.161.0.0/16 125.235.0.0/16}"
MY_IP2="${2:-}"
MY_IP3="${3:-}"
REGION="${AWS_REGION:-us-east-1}"
STACK="${STACK_NAME:-nt548-cfn}"
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
BUCKET="nt548-cfn-templates-${ACCOUNT}-${REGION}"

echo ">> Kiem tra credentials: account ${ACCOUNT}, region ${REGION}"
aws s3api head-bucket --bucket "$BUCKET" 2>/dev/null || {
  echo ">> Tao S3 bucket chua template: $BUCKET"
  aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" >/dev/null
}

echo ">> Validate template"
for f in main.yaml templates/*.yaml; do
  aws cloudformation validate-template --template-body "file://$f" >/dev/null && echo "   OK  $f"
done

echo ">> Package (upload nested templates len S3)"
aws cloudformation package --template-file main.yaml --s3-bucket "$BUCKET" \
  --output-template-file packaged.yaml --region "$REGION"

echo ">> Deploy stack $STACK"
aws cloudformation deploy --template-file packaged.yaml --stack-name "$STACK" \
  --region "$REGION" --parameter-overrides AllowedSshCidr="$MY_IP" AllowedSshCidr2="$MY_IP2" AllowedSshCidr3="$MY_IP3" \
  --tags Project=NT548-Lab02 Tool=CloudFormation

aws cloudformation describe-stacks --stack-name "$STACK" --region "$REGION" \
  --query 'Stacks[0].Outputs' --output table
