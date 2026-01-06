#!/usr/bin/env bash
set -euo pipefail

# Milesight UG67 compatible OpenVPN Server (TCP) + multi-clients that can see each other
#
# Usage:
#   sudo ./ug67_openvpn_tcp.sh init
#   sudo ./ug67_openvpn_tcp.sh add-client <client_name>
#
# Output client profiles:
#   /root/<client_name>_ug67_tcp.ovpn
#
# Notes:
# - UG67 typically cannot use tls-crypt-v2 or OpenVPN 2.5+ data-ciphers/GCM profiles reliably.
# - This script intentionally uses AES-256-CBC + SHA256 and NO tls-crypt-v2 to maximize compatibility.

ACTION="${1:-}"
CLIENT_NAME="${2:-}"

# ====== Settings ======
PROTO="tcp"
PORT="1194"
VPN_NET="10.8.0.0"
VPN_MASK="255.255.255.0"

EASYRSA_DIR="/etc/openvpn/easy-rsa"
OVPN_DIR="/etc/openvpn/server"
SERVER_CONF="${OVPN_DIR}/server.conf"

need_root() { [[ $EUID -eq 0 ]] || { echo "Run as root: sudo $0 ..."; exit 1; }; }

get_public_ip() {
  local ip=""
  ip="$(curl -fsS https://ifconfig.me 2>/dev/null || true)"
  if [[ -z "$ip" ]]; then
    echo "YOUR_SERVER_PUBLIC_IP"
  else
    echo "$ip"
  fi
}

install_packages() {
  apt-get update -y
  apt-get install -y openvpn easy-rsa ufw curl >/dev/null
}

prepare_easyrsa() {
  mkdir -p "${EASYRSA_DIR}" "${OVPN_DIR}"
  if [[ ! -f "${EASYRSA_DIR}/easyrsa" ]]; then
    cp -r /usr/share/easy-rsa/* "${EASYRSA_DIR}/"
    chmod -R 700 "${EASYRSA_DIR}"
  fi
}

init_pki_if_needed() {
  cd "${EASYRSA_DIR}"
  if [[ ! -d "pki" ]]; then
    ./easyrsa init-pki >/dev/null
  fi

  if [[ ! -f "pki/ca.crt" ]]; then
    EASYRSA_BATCH=1 ./easyrsa build-ca nopass >/dev/null
  fi
}

gen_server_material() {
  cd "${EASYRSA_DIR}"

  if [[ ! -f "pki/private/server.key" ]]; then
    EASYRSA_BATCH=1 ./easyrsa gen-req server nopass >/dev/null
  fi
  if [[ ! -f "pki/issued/server.crt" ]]; then
    EASYRSA_BATCH=1 ./easyrsa sign-req server server <<<'yes' >/dev/null
  fi

  if [[ ! -f "pki/dh.pem" ]]; then
    ./easyrsa gen-dh >/dev/null
  fi

  install -m 644 "pki/ca.crt"             "${OVPN_DIR}/ca.crt"
  install -m 644 "pki/issued/server.crt"  "${OVPN_DIR}/server.crt"
  install -m 600 "pki/private/server.key" "${OVPN_DIR}/server.key"
  install -m 644 "pki/dh.pem"             "${OVPN_DIR}/dh.pem"
}

write_server_conf() {
  cat > "${SERVER_CONF}" <<EOF
port ${PORT}
proto ${PROTO}
dev tun

user nobody
group nogroup

persist-key
persist-tun

topology subnet
server ${VPN_NET} ${VPN_MASK}

# ✅ allow VPN clients to reach each other
client-to-client

ca ${OVPN_DIR}/ca.crt
cert ${OVPN_DIR}/server.crt
key ${OVPN_DIR}/server.key
dh ${OVPN_DIR}/dh.pem

# ✅ UG67-friendly crypto
cipher AES-256-CBC
auth SHA256

remote-cert-tls client

keepalive 10 120
verb 3
EOF
}

enable_ip_forwarding() {
  sysctl -w net.ipv4.ip_forward=1 >/dev/null
  grep -q '^net.ipv4.ip_forward=1' /etc/sysctl.conf || echo 'net.ipv4.ip_forward=1' >> /etc/sysctl.conf
}

open_firewall() {
  ufw allow "${PORT}/${PROTO}" >/dev/null 2>&1 || true
}

start_server() {
  systemctl enable --now openvpn-server@server >/dev/null
  systemctl restart openvpn-server@server >/dev/null
}

add_client() {
  local name="$1"
  cd "${EASYRSA_DIR}"

  EASYRSA_BATCH=1 ./easyrsa gen-req "${name}" nopass >/dev/null
  EASYRSA_BATCH=1 ./easyrsa sign-req client "${name}" <<<'yes' >/dev/null

  local pub_ip
  pub_ip="$(get_public_ip)"

  local out="/root/${name}_ug67_tcp.ovpn"
  cat > "${out}" <<EOF
client
dev tun
proto ${PROTO}
remote ${pub_ip} ${PORT}

resolv-retry infinite
nobind
persist-key
persist-tun

remote-cert-tls server
auth SHA256
cipher AES-256-CBC
verb 3

<ca>
$(cat "${OVPN_DIR}/ca.crt")
</ca>

<cert>
$(cat "${EASYRSA_DIR}/pki/issued/${name}.crt")
</cert>

<key>
$(cat "${EASYRSA_DIR}/pki/private/${name}.key")
</key>
EOF

  chmod 600 "${out}"
  echo "✅ Client profile created: ${out}"
}

need_root

case "${ACTION}" in
  init)
    echo "[*] Installing packages..."
    install_packages
    echo "[*] Preparing Easy-RSA..."
    prepare_easyrsa
    echo "[*] Initializing PKI..."
    init_pki_if_needed
    echo "[*] Generating server certs..."
    gen_server_material
    echo "[*] Writing server config..."
    write_server_conf
    echo "[*] Enabling IP forwarding..."
    enable_ip_forwarding
    echo "[*] Opening firewall..."
    open_firewall
    echo "[*] Starting OpenVPN server..."
    start_server

    echo
    echo "✅ OpenVPN Server is up (TCP:${PORT})."
    echo "Next:"
    echo "  sudo $0 add-client ug67_1"
    echo "  sudo $0 add-client ug67_2"
    ;;

  add-client)
    if [[ -z "${CLIENT_NAME}" ]]; then
      echo "Usage: sudo $0 add-client <client_name>"
      exit 1
    fi
    if [[ ! -f "${SERVER_CONF}" ]]; then
      echo "Server not initialized. Run: sudo $0 init"
      exit 1
    fi
    add_client "${CLIENT_NAME}"
    ;;

  *)
    echo "Usage:"
    echo "  sudo $0 init"
    echo "  sudo $0 add-client <client_name>"
    exit 1
    ;;
esac
