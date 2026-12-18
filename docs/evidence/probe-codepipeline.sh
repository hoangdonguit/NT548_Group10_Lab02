#!/usr/bin/env bash
# Chung minh CodePipeline khong tao duoc trong Learner Lab: LabRole khong tin cay codepipeline.amazonaws.com
echo "== 1. Trust policy cua LabRole: cac service co chu 'code' =="
aws iam get-role --role-name LabRole --query 'Role.AssumeRolePolicyDocument.Statement[0].Principal.Service' --output text | tr '\t' '\n' | grep -i '^code'
echo "== 2. Thu tao pipeline voi LabRole =="
aws codepipeline create-pipeline --region us-east-1 --pipeline '{"name":"nt548-probe","roleArn":"arn:aws:iam::826996660802:role/LabRole","artifactStore":{"type":"S3","location":"nt548-cfn-templates-826996660802-us-east-1"},"stages":[{"name":"Source","actions":[{"name":"S","actionTypeId":{"category":"Source","owner":"AWS","provider":"CodeCommit","version":"1"},"configuration":{"RepositoryName":"nt548-lab02","BranchName":"main"},"outputArtifacts":[{"name":"o"}]}]},{"name":"Approve","actions":[{"name":"A","actionTypeId":{"category":"Approval","owner":"AWS","provider":"Manual","version":"1"}}]}]}' 2>&1 | tail -2
