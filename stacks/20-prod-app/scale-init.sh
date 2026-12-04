#!/bin/bash
# Runs on every web server of the scale-out tier.
# Installs nginx and writes one page that shows which server answered.
set -u
exec > >(tee /var/log/scale-init.log | logger -t web-init -s 2>/dev/console) 2>&1
echo "== 1) install nginx =="
until dnf install -y nginx; do
sleep 15
done
echo "== 2) ask AWS who this server is =="
MD=http://169.254.169.254/latest
HDR="X-aws-ec2-metadata-token-ttl-seconds: 300"
TOKEN=$(curl -s -X PUT "$MD/api/token" -H "$HDR")
AUTH="X-aws-ec2-metadata-token: $TOKEN"
ID=$(curl -s -H "$AUTH" "$MD/meta-data/instance-id")
AZ=$(curl -s -H "$AUTH" "$MD/meta-data/placement/availability-zone")
echo "== 3) write the page =="
mkdir -p /usr/share/nginx/html/scale
cat > /usr/share/nginx/html/scale/index.html <<PAGE
<h1>Scale-out web tier</h1>
<p>Server: $ID</p>
<p>Zone: $AZ</p>
PAGE
systemctl enable --now nginx
echo "== done =="