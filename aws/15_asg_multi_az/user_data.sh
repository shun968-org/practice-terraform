#!/bin/bash
# インスタンスの初回起動時に root で 1 回だけ実行される。
set -euo pipefail

# Web サーバーを入れる。パッケージの取得に外向きの経路が必要である。
dnf install -y httpd

# IMDSv2: まずトークンを取得し、そのトークンを付けてメタデータを読む。
IMDS="http://169.254.169.254/latest"
TOKEN=$(curl -sS -X PUT "${IMDS}/api/token" \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 300")

metadata() {
  curl -sS -H "X-aws-ec2-metadata-token: ${TOKEN}" "${IMDS}/meta-data/$1"
}

AZ=$(metadata placement/availability-zone)
AZ_ID=$(metadata placement/availability-zone-id)
INSTANCE_ID=$(metadata instance-id)

# どのインスタンスが応答したかを 1 行で返す。
echo "az=${AZ} az_id=${AZ_ID} instance_id=${INSTANCE_ID}" \
  > /var/www/html/index.html

systemctl enable --now httpd
