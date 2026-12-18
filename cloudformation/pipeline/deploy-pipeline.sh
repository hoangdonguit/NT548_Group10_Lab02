#!/usr/bin/env bash
# Tao CodeCommit + CodePipeline bang CloudFormation, upload nested templates len S3, push ma nguon len CodeCommit.
# Dung: ./cloudformation/pipeline/deploy-pipeline.sh <CIDR_SSH> [CIDR_SSH_2]
set -euo pipefail
cd "$(dirname "$0")/../.."
CIDR="${1:?Thieu CIDR, vd 1.2.3.4/32}"
CIDR2="${2:-}"
REGION="${AWS_REGION:-us-east-1}"
STACK=nt548-lab02-pipeline
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
BUCKET="nt548-lab02-pipeline-${ACCOUNT}-${REGION}"

aws cloudformation deploy --template-file cloudformation/pipeline/pipeline.yaml \
  --stack-name "$STACK" --region "$REGION" --capabilities CAPABILITY_IAM \
  --parameter-overrides AllowedSshCidr="$CIDR" AllowedSshCidr2="$CIDR2" CreatePipeline="${CREATE_PIPELINE:-false}"

if [ "${CREATE_PIPELINE:-false}" = true ]; then
  echo ">> Upload nested templates len s3://$BUCKET/templates/"
  aws s3 sync cloudformation/templates "s3://$BUCKET/templates" --delete --region "$REGION"
fi

URL="https://git-codecommit.${REGION}.amazonaws.com/v1/repos/nt548-lab02"
git remote get-url codecommit >/dev/null 2>&1 || git remote add codecommit "$URL"
git config credential.helper '!aws codecommit credential-helper $@'
git config credential.UseHttpPath true
echo ">> Push len CodeCommit (kich hoat pipeline)"
git push codecommit HEAD:main
[ "${CREATE_PIPELINE:-false}" = true ] && aws codepipeline get-pipeline-state --name nt548-lab02-cfn-pipeline --region "$REGION" \
  --query 'stageStates[].{stage:stageName,status:latestExecution.status}' --output table
