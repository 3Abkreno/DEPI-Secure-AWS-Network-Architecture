#!/bin/bash
# Turns this Ubuntu server into the project firewall:
# router + NAT + nftables rules + Suricata IDS.
# It serves two networks: Prod and Dev. They can reach the internet,
# but they cannot reach each other.
# Everything it prints goes to /var/log/firewall-init.log
# and to the EC2 system log (tag: fw-init).
set -u
exec > >(tee /var/log/firewall-init.log | logger -t fw-init -s 2>/dev/console) 2>&1

PROD_CIDR=10.10.0.0/16
DEV_CIDR=10.20.0.0/16
SPOKES="$PROD_CIDR, $DEV_CIDR"
INT_GW=10.200.1.1
INT_IP=10.200.1.10

echo "== 1) find the two network cards =="
# outside card = the one that already has a 10.200.2.x address
EXT_IF=""
until [ -n "$EXT_IF" ]; do
  sleep 3
  EXT_IF=$(ip -o -4 addr show | awk '$4 ~ /^10\.200\.2\./ {print $2; exit}')
done
# inside card = the other one
INT_IF=""
until [ -n "$INT_IF" ]; do
  sleep 3
  INT_IF=$(ls /sys/class/net | grep -v -x -e lo -e "$EXT_IF" | head -n 1)
done
echo "outside=$EXT_IF inside=$INT_IF"

echo "== 2) let Linux forward packets like a router =="
cat > /etc/sysctl.d/90-secure-net-fw.conf <<SYSCTL
net.ipv4.ip_forward = 1
net.ipv4.conf.all.send_redirects = 0
net.ipv4.conf.default.send_redirects = 0
net.ipv4.conf.all.rp_filter = 2
net.ipv4.conf.default.rp_filter = 2
SYSCTL
sysctl --system

echo "== 3) inside card address + routes back to Prod and Dev =="
cat > /usr/local/sbin/fw-routes.sh <<ROUTES
#!/bin/bash
ip link set dev $INT_IF up
ip addr replace $INT_IP/24 dev $INT_IF
ip route replace $PROD_CIDR via $INT_GW dev $INT_IF
ip route replace $DEV_CIDR via $INT_GW dev $INT_IF
ROUTES
chmod +x /usr/local/sbin/fw-routes.sh

cat > /etc/systemd/system/fw-routes.service <<UNIT
[Unit]
Description=Inside card address and routes back to Prod and Dev
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/sbin/fw-routes.sh

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now fw-routes.service

echo "== 4) install nftables =="
export DEBIAN_FRONTEND=noninteractive
until apt-get update; do
  sleep 10
done
apt-get install -y nftables

echo "== 5) firewall rules =="
cat > /etc/nftables.conf <<RULES
#!/usr/sbin/nft -f
flush ruleset

table inet filter {
  chain input {
    type filter hook input priority 0; policy drop;
    iif "lo" accept
    ct state established,related accept
    ip saddr { $SPOKES } icmp type echo-request accept
  }

  chain forward {
    type filter hook forward priority 0; policy drop;
    ct state established,related accept
    iifname "$INT_IF" oifname "$EXT_IF" ip saddr { $SPOKES } tcp dport { 80, 443 } counter accept
    iifname "$INT_IF" oifname "$EXT_IF" ip saddr { $SPOKES } icmp type echo-request counter accept
    counter log prefix "fw-drop: " drop
  }

  chain output {
    type filter hook output priority 0; policy accept;
  }
}

table ip nat {
  chain postrouting {
    type nat hook postrouting priority 100; policy accept;
    oifname "$EXT_IF" ip saddr { $SPOKES } masquerade
  }
}
RULES
systemctl enable nftables
nft -f /etc/nftables.conf
echo "firewall rules loaded"

echo "== 6) Suricata IDS (extra: a failure here must not stop the firewall) =="
apt-get install -y suricata || echo "suricata install failed"
if [ -f /etc/suricata/suricata.yaml ]; then
  sed -i "s/interface: eth0/interface: $INT_IF/g" /etc/suricata/suricata.yaml
  mkdir -p /etc/suricata/rules
  RULE='alert tls any any -> any any (msg:"SECURE-NET demo: TLS to example.com";'
  RULE="$RULE tls.sni; content:\"example.com\"; nocase; sid:1000001; rev:1;)"
  echo "$RULE" > /etc/suricata/rules/secure-net.rules
  suricata-update --local /etc/suricata/rules/secure-net.rules || true
  systemctl enable suricata
  systemctl restart suricata
fi

echo "== done =="