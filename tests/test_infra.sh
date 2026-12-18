#!/usr/bin/env bash
# Test cases kiểm tra hạ tầng đã triển khai (dùng chung cho Terraform và CloudFormation)
# Dùng:  ./tests/test_infra.sh <prefix> [IP_cua_ban/32]
#   Terraform:       ./tests/test_infra.sh tf-nt548  1.2.3.4/32
#   CloudFormation:  ./tests/test_infra.sh cfn-nt548 1.2.3.4/32
# Tham số IP (tuỳ chọn): 1 hoặc nhiều CIDR cách nhau bằng dấu phẩy, kiểm tra rule SSH có đúng các nguồn đó.
# Cần: AWS CLI đã cấu hình credentials (Learner Lab), jq không bắt buộc.
set -uo pipefail
P="${1:?Thieu prefix (tf-nt548 hoac cfn-nt548)}"
MYIP="${2:-}"
REGION="${AWS_REGION:-us-east-1}"
export AWS_DEFAULT_REGION="$REGION"

PASS=0; FAIL=0
ok()   { echo "  [PASS] $1"; PASS=$((PASS+1)); }
bad()  { echo "  [FAIL] $1"; FAIL=$((FAIL+1)); }
check(){ # check "mo ta" "gia tri thuc te" "gia tri mong doi"
  if [[ "$2" == "$3" ]]; then ok "$1 (= $2)"; else bad "$1 (thuc te: '$2', mong doi: '$3')"; fi
}
q() { aws ec2 "$@" --output text 2>/dev/null; }
nonempty() { [[ -n "$1" && "$1" != "None" ]]; }

echo "=============================================="
echo " TEST HA TANG: prefix=$P  region=$REGION"
echo "=============================================="

echo "[1] VPC"
VPC=$(q describe-vpcs --filters "Name=tag:Name,Values=${P}-vpc" --query 'Vpcs[0].VpcId')
if nonempty "$VPC"; then ok "VPC ton tai ($VPC)"; else bad "Khong tim thay VPC ${P}-vpc"; echo "Dung test vi khong co VPC"; exit 1; fi
check "VPC CIDR" "$(q describe-vpcs --vpc-ids "$VPC" --query 'Vpcs[0].CidrBlock')" "10.0.0.0/16"

echo "[2] Subnets"
PUB=$(q describe-subnets --filters "Name=vpc-id,Values=$VPC" "Name=tag:Name,Values=${P}-public-subnet" --query 'Subnets[0].SubnetId')
PRI=$(q describe-subnets --filters "Name=vpc-id,Values=$VPC" "Name=tag:Name,Values=${P}-private-subnet" --query 'Subnets[0].SubnetId')
nonempty "$PUB" && ok "Public Subnet ton tai ($PUB)" || bad "Khong co Public Subnet"
nonempty "$PRI" && ok "Private Subnet ton tai ($PRI)" || bad "Khong co Private Subnet"
check "Public Subnet tu cap public IP" "$(q describe-subnets --subnet-ids "$PUB" --query 'Subnets[0].MapPublicIpOnLaunch')" "True"
check "Private Subnet KHONG cap public IP" "$(q describe-subnets --subnet-ids "$PRI" --query 'Subnets[0].MapPublicIpOnLaunch')" "False"

echo "[3] Internet Gateway"
IGW=$(q describe-internet-gateways --filters "Name=attachment.vpc-id,Values=$VPC" --query 'InternetGateways[0].InternetGatewayId')
nonempty "$IGW" && ok "IGW da gan vao VPC ($IGW)" || bad "Khong co IGW gan vao VPC"
check "IGW trang thai attachment" "$(q describe-internet-gateways --internet-gateway-ids "$IGW" --query 'InternetGateways[0].Attachments[0].State')" "available"

echo "[4] Default Security Group"
DSG=$(q describe-security-groups --filters "Name=vpc-id,Values=$VPC" "Name=tag:Name,Values=${P}-default-sg" --query 'SecurityGroups[0].GroupId')
nonempty "$DSG" && ok "Default SG cua VPC ton tai ($DSG)" || bad "Khong co Default SG"
OPEN=$(q describe-security-groups --group-ids "$DSG" --query 'SecurityGroups[0].IpPermissions[].IpRanges[].CidrIp')
[[ -z "$OPEN" ]] && ok "Default SG khong mo ingress tu CIDR nao (chi self)" || bad "Default SG co ingress tu CIDR: $OPEN"

echo "[5] Route Tables"
PUBRT=$(q describe-route-tables --filters "Name=vpc-id,Values=$VPC" "Name=association.subnet-id,Values=$PUB" --query 'RouteTables[0].RouteTableId')
PRIRT=$(q describe-route-tables --filters "Name=vpc-id,Values=$VPC" "Name=association.subnet-id,Values=$PRI" --query 'RouteTables[0].RouteTableId')
nonempty "$PUBRT" && ok "Public RT gan voi Public Subnet ($PUBRT)" || bad "Public RT chua gan voi Public Subnet"
nonempty "$PRIRT" && ok "Private RT gan voi Private Subnet ($PRIRT)" || bad "Private RT chua gan voi Private Subnet"
PUBR=$(q describe-route-tables --route-table-ids "$PUBRT" --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].GatewayId")
check "Public RT: 0.0.0.0/0 -> IGW" "$PUBR" "$IGW"
PRIR=$(q describe-route-tables --route-table-ids "$PRIRT" --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'].NatGatewayId")
[[ "$PRIR" == nat-* ]] && ok "Private RT: 0.0.0.0/0 -> NAT Gateway ($PRIR)" || bad "Private RT khong tro vao NAT (thuc te: '$PRIR')"

echo "[6] NAT Gateway"
check "NAT Gateway trang thai" "$(q describe-nat-gateways --nat-gateway-ids "$PRIR" --query 'NatGateways[0].State')" "available"
check "NAT Gateway nam o Public Subnet" "$(q describe-nat-gateways --nat-gateway-ids "$PRIR" --query 'NatGateways[0].SubnetId')" "$PUB"
nonempty "$(q describe-nat-gateways --nat-gateway-ids "$PRIR" --query 'NatGateways[0].NatGatewayAddresses[0].PublicIp')" && ok "NAT Gateway co Elastic IP" || bad "NAT Gateway khong co EIP"

echo "[7] Security Groups"
PSG=$(q describe-security-groups --filters "Name=vpc-id,Values=$VPC" "Name=group-name,Values=${P}-public-ec2-sg" --query 'SecurityGroups[0].GroupId')
VSG=$(q describe-security-groups --filters "Name=vpc-id,Values=$VPC" "Name=group-name,Values=${P}-private-ec2-sg" --query 'SecurityGroups[0].GroupId')
nonempty "$PSG" && ok "Public EC2 SG ton tai ($PSG)" || bad "Khong co Public EC2 SG"
nonempty "$VSG" && ok "Private EC2 SG ton tai ($VSG)" || bad "Khong co Private EC2 SG"
check "Public SG: chi 1 rule ingress" "$(q describe-security-groups --group-ids "$PSG" --query 'length(SecurityGroups[0].IpPermissions)')" "1"
check "Public SG: port ingress" "$(q describe-security-groups --group-ids "$PSG" --query 'SecurityGroups[0].IpPermissions[0].FromPort')" "22"
PCIDR=$(q describe-security-groups --group-ids "$PSG" --query 'SecurityGroups[0].IpPermissions[0].IpRanges[].CidrIp' | tr '\t' ' ')
[[ " $PCIDR " != *" 0.0.0.0/0 "* ]] && ok "Public SG: SSH KHONG mo cho 0.0.0.0/0 (nguon: $PCIDR)" || bad "Public SG mo SSH cho 0.0.0.0/0 !!!"
if [[ -n "$MYIP" ]]; then
  IFS=',' read -ra WANT <<< "$MYIP"
  for w in "${WANT[@]}"; do
    [[ " $PCIDR " == *" $w "* ]] && ok "Public SG: cho phep SSH tu $w" || bad "Public SG thieu nguon SSH $w"
  done
fi
check "Private SG: ingress SSH nguon la Public SG" "$(q describe-security-groups --group-ids "$VSG" --query "SecurityGroups[0].IpPermissions[?FromPort==\`22\`].UserIdGroupPairs[0].GroupId")" "$PSG"
PRIV_CIDR=$(q describe-security-groups --group-ids "$VSG" --query 'SecurityGroups[0].IpPermissions[].IpRanges[].CidrIp')
[[ -z "$PRIV_CIDR" ]] && ok "Private SG: khong nhan traffic tu CIDR nao (chi tu Public SG)" || bad "Private SG co ingress tu CIDR: $PRIV_CIDR"

echo "[8] EC2 instances"
PUBI=$(q describe-instances --filters "Name=tag:Name,Values=${P}-public-ec2" "Name=instance-state-name,Values=running,pending" --query 'Reservations[0].Instances[0].InstanceId')
PRII=$(q describe-instances --filters "Name=tag:Name,Values=${P}-private-ec2" "Name=instance-state-name,Values=running,pending" --query 'Reservations[0].Instances[0].InstanceId')
nonempty "$PUBI" && ok "Public EC2 ton tai ($PUBI)" || bad "Khong co Public EC2"
nonempty "$PRII" && ok "Private EC2 ton tai ($PRII)" || bad "Khong co Private EC2"
check "Public EC2 trang thai" "$(q describe-instances --instance-ids "$PUBI" --query 'Reservations[0].Instances[0].State.Name')" "running"
check "Private EC2 trang thai" "$(q describe-instances --instance-ids "$PRII" --query 'Reservations[0].Instances[0].State.Name')" "running"
check "Public EC2 o Public Subnet" "$(q describe-instances --instance-ids "$PUBI" --query 'Reservations[0].Instances[0].SubnetId')" "$PUB"
check "Private EC2 o Private Subnet" "$(q describe-instances --instance-ids "$PRII" --query 'Reservations[0].Instances[0].SubnetId')" "$PRI"
PUBIP=$(q describe-instances --instance-ids "$PUBI" --query 'Reservations[0].Instances[0].PublicIpAddress')
nonempty "$PUBIP" && ok "Public EC2 co public IP ($PUBIP)" || bad "Public EC2 khong co public IP"
PRIPUB=$(q describe-instances --instance-ids "$PRII" --query 'Reservations[0].Instances[0].PublicIpAddress')
nonempty "$PRIPUB" && bad "Private EC2 lai co public IP ($PRIPUB)" || ok "Private EC2 KHONG co public IP"
check "Public EC2 dung Public SG" "$(q describe-instances --instance-ids "$PUBI" --query 'Reservations[0].Instances[0].SecurityGroups[0].GroupId')" "$PSG"
check "Private EC2 dung Private SG" "$(q describe-instances --instance-ids "$PRII" --query 'Reservations[0].Instances[0].SecurityGroups[0].GroupId')" "$VSG"
PRIIP=$(q describe-instances --instance-ids "$PRII" --query 'Reservations[0].Instances[0].PrivateIpAddress')

echo "[9] Ket noi thuc te (SSH) - can ssh-agent co labsuser.pem"
KEY="${KEY_FILE:-$HOME/.ssh/labsuser.pem}"
if [[ ! -f "$KEY" ]]; then
  echo "  [SKIP] Khong thay $KEY. Dat KEY_FILE=/duong/dan/labsuser.pem de chay phan nay."
else
  eval "$(ssh-agent -s)" >/dev/null; ssh-add "$KEY" 2>/dev/null
  SSHO="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ConnectTimeout=10 -o LogLevel=ERROR"
  # 9.1 SSH tu may nguoi dung -> Public EC2
  if ssh $SSHO -A ec2-user@"$PUBIP" 'echo ok' 2>/dev/null | grep -q ok; then ok "SSH tu Internet -> Public EC2"; else bad "Khong SSH duoc vao Public EC2 (IP nguon co dung $MYIP khong?)"; fi
  # 9.2 Private EC2 khong truy cap truc tiep duoc tu Internet (khong co public IP -> hien nhien), kiem tra tu Public EC2 -> Private EC2
  if ssh $SSHO -A ec2-user@"$PUBIP" "ssh $SSHO ec2-user@$PRIIP 'echo ok'" 2>/dev/null | grep -q ok; then ok "SSH Public EC2 -> Private EC2 (bastion)"; else bad "Khong SSH duoc Public -> Private"; fi
  # 9.3 Private EC2 ra Internet qua NAT: IP public thay duoc phai = EIP cua NAT
  NATIP=$(q describe-nat-gateways --nat-gateway-ids "$PRIR" --query 'NatGateways[0].NatGatewayAddresses[0].PublicIp')
  OUTIP=$(ssh $SSHO -A ec2-user@"$PUBIP" "ssh $SSHO ec2-user@$PRIIP 'curl -s --max-time 10 https://checkip.amazonaws.com'" 2>/dev/null | tr -d '[:space:]')
  check "Private EC2 ra Internet qua NAT (IP ra ngoai = EIP cua NAT)" "$OUTIP" "$NATIP"
  # 9.4 Public EC2 ra Internet truc tiep qua IGW: IP ra ngoai = public IP cua no
  OUTPUB=$(ssh $SSHO ec2-user@"$PUBIP" 'curl -s --max-time 10 https://checkip.amazonaws.com' 2>/dev/null | tr -d '[:space:]')
  check "Public EC2 ra Internet qua IGW (IP ra ngoai = public IP)" "$OUTPUB" "$PUBIP"
  ssh-agent -k >/dev/null 2>&1 || true
fi

echo "=============================================="
echo " KET QUA: PASS=$PASS  FAIL=$FAIL"
echo "=============================================="
[[ $FAIL -eq 0 ]]
