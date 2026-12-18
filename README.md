# NT548 - Bài tập thực hành 02 (Nhóm 10)

Quản lý và triển khai hạ tầng AWS và ứng dụng microservices với Terraform, CloudFormation, GitHub Actions, AWS CodePipeline và Jenkins.

Thành viên: Hoàng Xuân Đồng (23520297), Nguyễn Lê Trọng Nhân (23521081), Nguyễn Hữu Phước (23521233). Lớp NT548.R11.

Môi trường: AWS Academy Learner Lab, region `us-east-1`, không tạo được IAM user/role mới (dùng `LabRole`, `LabInstanceProfile`, key pair `vockey`).

## 1. Cấu trúc thư mục

```
.github/workflows/terraform.yml   Phần 1: GitHub Actions (Checkov + Terraform fmt/validate/plan/apply/destroy)
terraform/                        Phần 1: VPC, Route Tables, NAT Gateway, Security Groups, EC2 (modules)
  ci/checkov-vars.tfvars.json     biến giả cho Checkov
cloudformation/                   Phần 2: cùng hạ tầng bằng CloudFormation (nested stacks)
  pipeline/pipeline.yaml          CodeCommit + CodePipeline
  pipeline/deploy-pipeline.sh     tạo pipeline và push mã lên CodeCommit
buildspec.yml                     (CodeBuild bị Learner Lab chặn, giữ để tham khảo)
.taskcat.yml                      cấu hình Taskcat
app/                              Phần 3: 3 microservices Flask (frontend, product-service, order-service)
k8s/                              manifest Kubernetes (namespace nt548)
jenkins/                          Phần 3: Jenkinsfile, Dockerfile Jenkins, docker-compose, JCasC, bootstrap
jenkins/infra/                    Terraform tạo EC2 chạy Jenkins + SonarQube + k3s + registry
scripts/bootstrap-backend.sh      tạo S3 bucket lưu Terraform state
tests/                            test_infra.sh (Phần 1, 2), test_cicd.sh (Phần 3)
```

## 2. Cài đặt môi trường (máy cá nhân)

Cần: `git`, `terraform >= 1.10`, `aws` CLI v2, `docker`, `python3`. Tùy chọn để chạy thử cục bộ:

```bash
python3 -m venv .venv && . .venv/bin/activate
pip install checkov cfn-lint taskcat "setuptools<81"
```

Credentials Learner Lab (đổi mỗi phiên): vào AWS Details > AWS CLI > Show, dán vào `~/.aws/credentials` (đủ 3 dòng, gồm `aws_session_token`), rồi:

```bash
aws configure set region us-east-1
aws sts get-caller-identity        # phải ra ...voclabs...
curl -s -4 https://checkip.amazonaws.com   # IP công khai để cho vào allowed_ssh_cidrs
```

## 3. Phần 1 - Terraform + GitHub Actions + Checkov

### 3.1 Kiểm tra cục bộ (không cần AWS)

```bash
cd terraform
terraform fmt -check -recursive
terraform init -backend=false && terraform validate
checkov -d . --framework terraform --var-file ci/checkov-vars.tfvars.json
```

Kết quả mong đợi: `Failed checks: 0`. Một số check được bỏ qua có chủ đích bằng `#checkov:skip=...` kèm lý do ngay trong mã (bastion cần public IP, Learner Lab không cho tạo IAM role, VPC Flow Logs cần IAM/KMS).

### 3.2 Chuẩn bị state trên S3 (một lần cho mỗi tài khoản)

```bash
./scripts/bootstrap-backend.sh     # tạo bucket nt548-lab02-tfstate-<account>, ghi terraform/backend.hcl
```

### 3.3 Cấu hình GitHub (Settings > Secrets and variables > Actions)

| Loại | Tên | Giá trị |
|---|---|---|
| Secret | `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` | lấy ở AWS Details của Learner Lab (hết hạn mỗi phiên, phải cập nhật lại) |
| Variable | `TF_STATE_BUCKET` | tên bucket từ bước 3.2 |
| Variable | `ALLOWED_SSH_CIDRS` | ví dụ `["1.2.3.4/32"]` |

### 3.4 Chạy workflow

- Push/PR vào `terraform/**`: chạy job `checkov` rồi `terraform` (fmt, validate, plan).
- Actions > "Terraform CI/CD" > Run workflow > chọn `apply` để triển khai, `destroy` để xóa.

### 3.5 Kiểm tra kết quả

```bash
./tests/test_infra.sh tf-nt548 <IP/32>
```

hoặc xem trong AWS Console (VPC, Subnets, Route tables, NAT gateways, Security groups, EC2). SSH: `ssh-add ~/.ssh/labsuser.pem; ssh -A ec2-user@<public-ip>`, rồi `ssh ec2-user@<private-ip>`.

## 4. Phần 2 - CloudFormation + cfn-lint + Taskcat + CodePipeline

> **Lưu ý về CodeBuild:** Learner Lab chặn `codebuild:CreateProject` bằng explicit deny (policy `Pvoclabs2` với người dùng `voclabs`, policy `VocLabPolicy2` với `LabRole`), nên không thể tạo CodeBuild project (đã thử qua CLI và CloudFormation với `LabRole`). `buildspec.yml` vẫn được giữ trong repo (nội dung cfn-lint + Taskcat + package) để dùng được ở tài khoản AWS thường. Trong Learner Lab, cfn-lint và Taskcat chạy ngoài pipeline (máy cá nhân hoặc GitHub Actions `cloudformation.yml`), còn CodePipeline thực hiện Source (CodeCommit), Plan (change set), Approval, Deploy.

### 4.1 Kiểm tra cục bộ

```bash
cfn-lint -i W3002 -- cloudformation/main.yaml cloudformation/templates/*.yaml cloudformation/main-pipeline.yaml cloudformation/pipeline/pipeline.yaml && echo "cfn-lint OK"
# Taskcat: nested template đọc từ S3, nên upload trước
aws s3 sync cloudformation/templates s3://nt548-cfn-templates-<account>-us-east-1/templates
taskcat test run      # tạo stack thử (có NAT), kiểm tra CREATE_COMPLETE, rồi tự xóa
```
Log chạy thực tế: `docs/evidence/taskcat-run.log`.

### 4.2 Triển khai trực tiếp (không qua pipeline)

```bash
./cloudformation/deploy.sh <IP/32>
./tests/test_infra.sh cfn-nt548 <IP/32>
./cloudformation/destroy.sh
```

### 4.3 Triển khai pipeline

```bash
./cloudformation/pipeline/deploy-pipeline.sh <IP/32> [IP2/32]
```

Script tạo stack `nt548-lab02-pipeline` (CodeCommit repo `nt548-lab02`, CodePipeline `nt548-lab02-cfn-pipeline`, S3 bucket artifact), upload nested template lên S3 rồi push mã lên CodeCommit. Pipeline gồm:

1. Source: CodeCommit (nhánh `main`).
2. Plan: CloudFormation `CHANGE_SET_REPLACE` (template `cloudformation/main-pipeline.yaml`), sau đó Manual approval.
3. Deploy: CloudFormation `CHANGE_SET_EXECUTE`, tạo/cập nhật stack `nt548-cfn-pipeline` (tiền tố `cfn-pl-nt548`).

Kiểm tra: Console > CodePipeline > `nt548-lab02-cfn-pipeline` (bấm Approve ở stage Plan), CloudFormation > stack `nt548-cfn-pipeline`, `./tests/test_infra.sh cfn-pl-nt548 <IP/32>`. Mỗi commit mới lên CodeCommit tự chạy lại pipeline.

Dọn dẹp: `./cloudformation/pipeline/destroy-pipeline.sh`.

## 5. Phần 3 - Jenkins + Docker + Kubernetes + SonarQube + Trivy

Kiến trúc: một EC2 `t3.large` (default VPC) chạy bằng Docker Compose: Jenkins, SonarQube (+PostgreSQL), registry `localhost:5000`; cùng máy chạy Kubernetes **k3s**. Jenkins build image, đẩy vào registry, `kubectl apply` lên k3s.

### 5.1 Chạy thử ứng dụng cục bộ

```bash
cd app
for s in product-service order-service frontend; do (cd $s && pip install -q -r requirements.txt -r requirements-dev.txt && pytest -q); done
docker compose up --build     # frontend ở http://localhost:8080/api/products
```

### 5.2 Dựng máy CI/CD

```bash
cd jenkins/infra
cp terraform.tfvars.example terraform.tfvars   # sửa allowed_cidrs, (repo_url nếu fork)
terraform init && terraform apply
```

Chờ khoảng 10-15 phút để cloud-init cài xong (`ssh ...` rồi `sudo tail -f /var/log/cicd-bootstrap.log` đến dòng `BOOTSTRAP XONG`). Địa chỉ: Jenkins `:8080` (admin / `jenkins_admin_password`), SonarQube `:9000` (admin / `sonar_admin_password`). Repo GitHub phải public để Jenkins checkout.

### 5.3 Chạy pipeline

Jenkins > job `nt548-microservices` > Build Now. Các stage trong `jenkins/Jenkinsfile`: Checkout, Unit test, SonarQube analysis, Quality Gate, Docker build, Trivy scan, Push image, Deploy to Kubernetes, Smoke test.

### 5.4 Kiểm tra

```bash
./tests/test_cicd.sh <public-ip>
```

Kiểm tra thủ công: SonarQube > Projects (3 project `nt548-*`, Quality Gate Passed); Jenkins > Stage View, Test Result, Artifacts (`trivy-reports`); trên EC2 `kubectl -n nt548 get pods,svc`; trình duyệt `http://<public-ip>:30080/api/products`.

### 5.5 Dọn dẹp

```bash
cd jenkins/infra && terraform destroy
```

## 6. Dọn dẹp toàn bộ (tránh tốn ngân sách Learner Lab)

Destroy theo thứ tự: Terraform Phần 1 (workflow `destroy` hoặc `terraform destroy`), stack CloudFormation, `jenkins/infra`; kiểm tra Console không còn EC2, NAT Gateway, Elastic IP, VPC thừa trước khi End Lab.
