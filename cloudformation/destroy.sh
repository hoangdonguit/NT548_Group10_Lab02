#!/usr/bin/env bash
# Xóa toàn bộ hạ tầng CloudFormation (nhớ làm khi xong để khỏi tốn tiền NAT Gateway)
set -euo pipefail
REGION="${AWS_REGION:-us-east-1}"
STACK="${STACK_NAME:-nt548-cfn}"
aws cloudformation delete-stack --stack-name "$STACK" --region "$REGION"
echo ">> Dang xoa stack $STACK ... (cho hoan tat)"
aws cloudformation wait stack-delete-complete --stack-name "$STACK" --region "$REGION"
echo ">> Da xoa xong. (Bucket S3 chua template giu lai, khong ton phi dang ke)"
