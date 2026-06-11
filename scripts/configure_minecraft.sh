#!/bin/bash
set -euo pipefail

MINECRAFT_DIR="/opt/minecraft/server"
MINECRAFT_USER="minecraft"
RCON_PASSWORD="AcmeRconStopOnly123"

dnf install -y java-21-amazon-corretto-headless python3

if ! id "$MINECRAFT_USER" >/dev/null 2>&1; then
    useradd --system --home-dir /opt/minecraft --shell /sbin/nologin "$MINECRAFT_USER"
fi

mkdir -p "$MINECRAFT_DIR"
cd "$MINECRAFT_DIR"

MINECRAFT_VERSION="1.21.1"

SERVER_URL=$(python3 - "$MINECRAFT_VERSION" <<'PY'
import json
import sys
import urllib.request

target_version = sys.argv[1]
manifest_url = "https://piston-meta.mojang.com/mc/game/version_manifest_v2.json"

with urllib.request.urlopen(manifest_url) as response:
    manifest = json.load(response)

version_url = None
for version in manifest["versions"]:
    if version["id"] == target_version:
        version_url = version["url"]
        break

if version_url is None:
    raise SystemExit(f"Could not find Minecraft version {target_version}")

with urllib.request.urlopen(version_url) as response:
    version_data = json.load(response)

print(version_data["downloads"]["server"]["url"])
PY
)

python3 - "$SERVER_URL" <<'PY'
import sys
import urllib.request

url = sys.argv[1]
urllib.request.urlretrieve(url, "server.jar")
PY

cat > eula.txt <<'EOF_EULA'
eula=true
EOF_EULA

cat > server.properties <<EOF_PROPS
motd=Acme Corp Minecraft Server
server-port=25565
enable-query=true
query.port=25565
enable-rcon=true
rcon.port=25575
rcon.password=${RCON_PASSWORD}
rcon.ip=127.0.0.1
online-mode=true
difficulty=easy
spawn-protection=16
max-players=20
EOF_PROPS

cat > /usr/local/bin/minecraft-rcon-stop.py <<'PY'
#!/usr/bin/env python3
import socket
import struct
import sys

def packet(request_id, packet_type, payload):
    body = struct.pack("<ii", request_id, packet_type) + payload.encode() + b"\x00\x00"
    return struct.pack("<i", len(body)) + body

def read_packet(sock):
    size_data = sock.recv(4)
    if not size_data:
        raise RuntimeError("No response from RCON server")
    size = struct.unpack("<i", size_data)[0]
    data = b""
    while len(data) < size:
        chunk = sock.recv(size - len(data))
        if not chunk:
            break
        data += chunk
    return data

def main():
    host = sys.argv[1]
    port = int(sys.argv[2])
    password = sys.argv[3]

    with socket.create_connection((host, port), timeout=10) as sock:
        sock.sendall(packet(1, 3, password))
        auth_response = read_packet(sock)
        request_id = struct.unpack("<i", auth_response[:4])[0]

        if request_id == -1:
            raise SystemExit("RCON authentication failed")

        sock.sendall(packet(2, 2, "stop"))
        read_packet(sock)

if __name__ == "__main__":
    main()
PY

chmod +x /usr/local/bin/minecraft-rcon-stop.py

chown -R "$MINECRAFT_USER:$MINECRAFT_USER" /opt/minecraft

cat > /etc/systemd/system/minecraft.service <<EOF_SERVICE
[Unit]
Description=Minecraft Server
After=network.target

[Service]
User=minecraft
WorkingDirectory=/opt/minecraft/server
ExecStart=/usr/bin/java -Xms768M -Xmx768M -jar server.jar nogui
ExecStop=/usr/local/bin/minecraft-rcon-stop.py 127.0.0.1 25575 ${RCON_PASSWORD}
Restart=on-failure
RestartSec=10
TimeoutStopSec=120
SuccessExitStatus=0 143

[Install]
WantedBy=multi-user.target
EOF_SERVICE

systemctl daemon-reload
systemctl enable minecraft
systemctl restart minecraft
sleep 20
systemctl status minecraft --no-pager
