#!/usr/bin/env bash
# Chay tren EC2 (Amazon Linux 2023) bang root: cai Docker, k3s, roi dung Jenkins + SonarQube + registry.
# Tien trinh ghi vao /var/log/cicd-bootstrap.log
set -euxo pipefail
exec > >(tee -a /var/log/cicd-bootstrap.log) 2>&1
CICD=/opt/cicd
cd "$CICD"
source "$CICD/bootstrap.env"   # REPO_URL, JENKINS_ADMIN_PASSWORD, SONAR_ADMIN_PASSWORD

echo "== 1. Docker + compose"
dnf install -y docker git
systemctl enable --now docker
mkdir -p /usr/local/lib/docker/cli-plugins
curl -fsSL https://github.com/docker/compose/releases/download/v2.29.7/docker-compose-linux-x86_64 \
  -o /usr/local/lib/docker/cli-plugins/docker-compose
chmod +x /usr/local/lib/docker/cli-plugins/docker-compose

echo "== 2. Kernel setting cho SonarQube (Elasticsearch)"
sysctl -w vm.max_map_count=262144 fs.file-max=65536
printf 'vm.max_map_count=262144\nfs.file-max=65536\n' > /etc/sysctl.d/99-sonarqube.conf

echo "== 3. k3s (Kubernetes) + registry khong TLS tren localhost:5000"
mkdir -p /etc/rancher/k3s
cat > /etc/rancher/k3s/registries.yaml <<'EOT'
mirrors:
  "localhost:5000":
    endpoint:
      - "http://localhost:5000"
EOT
curl -sfL https://get.k3s.io | INSTALL_K3S_EXEC="--write-kubeconfig-mode 644 --disable traefik" sh -
until kubectl --kubeconfig /etc/rancher/k3s/k3s.yaml get nodes 2>/dev/null | grep -q " Ready"; do sleep 5; done
cp /etc/rancher/k3s/k3s.yaml /opt/cicd/kubeconfig
chmod 644 /opt/cicd/kubeconfig

echo "== 4. Khoi dong SonarQube + registry"
echo "JENKINS_ADMIN_PASSWORD=$JENKINS_ADMIN_PASSWORD" > .env
echo "REPO_URL=$REPO_URL" >> .env
echo "SONAR_TOKEN=pending" >> .env
docker compose up -d registry sonar-db sonarqube
until curl -sf http://localhost:9000/api/system/status | grep -q '"status":"UP"'; do sleep 10; done

echo "== 5. Cau hinh SonarQube: doi mat khau admin, tao token, webhook toi Jenkins"
curl -sf -u admin:admin -X POST "http://localhost:9000/api/users/change_password" \
  -d "login=admin&previousPassword=admin&password=$SONAR_ADMIN_PASSWORD" || true
TOKEN=$(curl -sf -u "admin:$SONAR_ADMIN_PASSWORD" -X POST "http://localhost:9000/api/user_tokens/generate" \
  -d "name=jenkins-$(date +%s)" | jq -r .token)
curl -sf -u "admin:$SONAR_ADMIN_PASSWORD" -X POST "http://localhost:9000/api/webhooks/create" \
  -d "name=jenkins&url=http://localhost:8080/sonarqube-webhook/" || true
sed -i "s/^SONAR_TOKEN=.*/SONAR_TOKEN=$TOKEN/" .env

echo "== 6. Build + chay Jenkins"
docker compose up -d --build jenkins
echo "BOOTSTRAP XONG: Jenkins :8080, SonarQube :9000, k3s API :6443, registry :5000"
touch /opt/cicd/BOOTSTRAP_DONE
