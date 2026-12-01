#!/usr/bin/env bash
# Publish the current checkout to the Oracle Cloud server and (re)build it there.
#   deploy/oracle/deploy.sh                # uses the defaults below
#   ORACLE_HOST=1.2.3.4 ORACLE_KEY=~/.ssh/key deploy/oracle/deploy.sh
# Settings live only on the server in /opt/yourein/.env (see set-secrets.sh); nothing secret is copied from here.
set -euo pipefail
HOST="${ORACLE_HOST:-130.210.19.135}"
KEY="${ORACLE_KEY:-$HOME/.ssh/apex_oracle}"
USER_="${ORACLE_USER:-ubuntu}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SSH=(ssh -i "$KEY" -o BatchMode=yes "$USER_@$HOST")

echo "→ copying code to $HOST:/opt/yourein/app"
"${SSH[@]}" 'sudo mkdir -p /opt/yourein/app && sudo chown -R $USER /opt/yourein/app'
rsync -az --delete -e "ssh -i $KEY -o BatchMode=yes" \
  --exclude node_modules --exclude .next --exclude .data --exclude .git --exclude .vercel \
  --exclude '.env' --exclude '.env*.local' --exclude '*.tsbuildinfo' --exclude 'deploy/oracle/.env' \
  "$ROOT/" "$USER_@$HOST:/opt/yourein/app/"
"${SSH[@]}" 'sudo cp /opt/yourein/app/deploy/oracle/docker-compose.yml /opt/yourein/docker-compose.yml && sudo touch /opt/yourein/.env && sudo chmod 600 /opt/yourein/.env'

echo "→ building and restarting (takes a few minutes)"
"${SSH[@]}" 'cd /opt/yourein && sudo docker compose up -d --build 2>&1 | tail -5 && sudo docker image prune -f >/dev/null'
echo "→ waiting for the site to answer"
for i in $(seq 1 30); do
  if "${SSH[@]}" 'sudo docker exec yourein-web node -e "fetch(\"http://127.0.0.1:3000/robots.txt\").then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"' 2>/dev/null; then
    echo "✓ YoureIn is running"; exit 0
  fi
  sleep 4
done
echo "✗ the site did not answer; logs:"; "${SSH[@]}" 'sudo docker logs --tail 40 yourein-web'; exit 1
