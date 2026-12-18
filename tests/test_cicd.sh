#!/usr/bin/env bash
# Kiem tra ket qua Phan 3 (chay tren may cua ban): ./tests/test_cicd.sh <PUBLIC_IP_EC2_CICD>
set -uo pipefail
IP="${1:?Thieu public IP cua EC2 CI/CD}"
PASS=0; FAIL=0
t() { if eval "$2" >/dev/null 2>&1; then echo "  [PASS] $1"; PASS=$((PASS+1)); else echo "  [FAIL] $1"; FAIL=$((FAIL+1)); fi; }
t "Jenkins dang chay (:8080)"         "curl -s -o /dev/null -w '%{http_code}' http://$IP:8080/login | grep -q 200"
t "SonarQube UP (:9000)"              "curl -s http://$IP:9000/api/system/status | grep -q UP"
t "Frontend /health (NodePort 30080)" "curl -sf http://$IP:30080/health"
t "GET /api/products qua gateway"     "curl -sf http://$IP:30080/api/products | grep -q 'Terraform Book'"
t "POST /api/orders qua gateway"      "curl -sf -X POST -H 'Content-Type: application/json' -d '{\"product_id\":2,\"quantity\":2}' http://$IP:30080/api/orders | grep -q '\"total\":19.0'"
echo "Ket qua: $PASS pass, $FAIL fail"; [ "$FAIL" -eq 0 ]
