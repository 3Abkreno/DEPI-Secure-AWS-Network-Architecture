#!/bin/bash
# Installs PeerTube + PostgreSQL + Redis + nginx on this server with Docker.
# Everything it prints goes to /var/log/peertube-init.log
# and to the EC2 system log (tag: pt-init).
set -u
exec > >(tee /var/log/peertube-init.log | logger -t pt-init -s 2>/dev/console) 2>&1
REGION=us-east-1
PARAM=/secure-net/peertube/hostname
DIR=/opt/peertube
echo "== 1) wait for internet (it comes through the TGW and firewall) =="
until curl -s -m 5 -o /dev/null https://registry-1.docker.io/v2/; do
echo "no internet yet - retry in 30s"
sleep 30
done
echo "== 2) install Docker =="
until dnf install -y docker; do
sleep 20
done
systemctl enable --now docker
echo "== 3) add 2 GB of swap =="
if [ ! -f /swapfile ]; then
dd if=/dev/zero of=/swapfile bs=1M count=2048
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile
fi
echo "== 4) wait for the site name (50-edge writes it) =="
GET=(aws ssm get-parameter --region "$REGION" --name "$PARAM")
GET+=(--query Parameter.Value --output text)
HOST=""
while true; do
HOST=$("${GET[@]}" 2>/dev/null) || HOST=""
if [ -n "$HOST" ] && [ "$HOST" != "None" ]; then
break
fi
echo "site name not ready - retry in 30s"
sleep 30
done
echo "site name: $HOST"
echo "== 5) passwords (created once, kept on the server only) =="
mkdir -p "$DIR/nginx"
if [ ! -f "$DIR/secrets.env" ]; then
echo "DB_PASS=$(openssl rand -hex 16)" > "$DIR/secrets.env"
echo "PT_SECRET=$(openssl rand -hex 32)" >> "$DIR/secrets.env"
echo "ROOT_PASS=$(openssl rand -hex 8)" >> "$DIR/secrets.env"
chmod 600 "$DIR/secrets.env"
fi
. "$DIR/secrets.env"
echo "== 6) nginx config (the doorman in front of PeerTube) =="
cat > "$DIR/nginx/default.conf" <<'NGINX'
map $http_upgrade $connection_upgrade {
default upgrade;
'' close;
}
server {
listen 80;
server_name _;
client_max_body_size 0;
location / {
proxy_pass http://peertube:9000;
proxy_http_version 1.1;
proxy_set_header Host $host;
proxy_set_header X-Real-IP $remote_addr;
proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
proxy_set_header X-Forwarded-Proto https;
proxy_set_header Upgrade $http_upgrade;
proxy_set_header Connection $connection_upgrade;
proxy_request_buffering off;
proxy_read_timeout 600s;
proxy_send_timeout 600s;
}
}
NGINX
echo "== 7) start the four containers =="
docker network create --subnet 172.18.0.0/16 ptnet
COMMON=(-d --restart unless-stopped --network ptnet)
PG=(--name postgres)
PG+=(-e POSTGRES_USER=peertube -e POSTGRES_DB=peertube)
PG+=(-e "POSTGRES_PASSWORD=$DB_PASS")
PG+=(-v pt-db:/var/lib/postgresql/data)
docker run "${COMMON[@]}" "${PG[@]}" postgres:16-alpine
RD=(--name redis -v pt-redis:/data)
docker run "${COMMON[@]}" "${RD[@]}" redis:7-alpine
sleep 20
PT=(--name peertube)
PT+=(-e PEERTUBE_DB_HOSTNAME=postgres -e PEERTUBE_DB_NAME=peertube)
PT+=(-e PEERTUBE_DB_USERNAME=peertube -e PEERTUBE_DB_SSL=false)
PT+=(-e "PEERTUBE_DB_PASSWORD=$DB_PASS")
PT+=(-e PEERTUBE_REDIS_HOSTNAME=redis)
PT+=(-e "PEERTUBE_WEBSERVER_HOSTNAME=$HOST")
PT+=(-e PEERTUBE_WEBSERVER_PORT=443 -e PEERTUBE_WEBSERVER_HTTPS=true)
PT+=(-e 'PEERTUBE_TRUST_PROXY=["127.0.0.1","loopback","172.18.0.0/16"]')
PT+=(-e "PEERTUBE_SECRET=$PT_SECRET")
PT+=(-e PEERTUBE_ADMIN_EMAIL=admin@example.com)
PT+=(-e "PT_INITIAL_ROOT_PASSWORD=$ROOT_PASS")
PT+=(-e PEERTUBE_SIGNUP_ENABLED=false)
PT+=(-v pt-data:/data -v pt-config:/config)
docker run "${COMMON[@]}" "${PT[@]}" chocobozzz/peertube:production-bookworm
NG=(--name nginx -p 80:80)
NG+=(-v "$DIR/nginx/default.conf:/etc/nginx/conf.d/default.conf:ro")
docker run "${COMMON[@]}" "${NG[@]}" nginx:alpine
echo "== 8) wait until PeerTube answers =="
for i in $(seq 1 40); do
if curl -s -f -m 5 -o /dev/null http://localhost/api/v1/ping; then
echo "PeerTube is up"
break
fi
sleep 15
done
echo "URL: https://$HOST" > "$DIR/INFO.txt"
echo "user: root" >> "$DIR/INFO.txt"
echo "password: $ROOT_PASS" >> "$DIR/INFO.txt"
chmod 600 "$DIR/INFO.txt"
docker ps
echo "== done =="
