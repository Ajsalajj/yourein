#!/usr/bin/env bash
# Enter YoureIn's production settings on the Oracle server, one at a time. Typing is hidden and values go
# straight to /opt/yourein/.env on the server (readable only by root). Press Enter to keep a current value.
#   deploy/oracle/set-secrets.sh            # all settings
#   deploy/oracle/set-secrets.sh RAZORPAY_KEY_SECRET   # just one
set -euo pipefail
HOST="${ORACLE_HOST:-130.210.19.135}"
KEY="${ORACLE_KEY:-$HOME/.ssh/apex_oracle}"
USER_="${ORACLE_USER:-ubuntu}"
SSH=(ssh -i "$KEY" -o BatchMode=yes "$USER_@$HOST")

# name | secret? | where to find it
SETTINGS=(
  "DATABASE_URL|yes|Neon → your project → Connection string (pooled), starts with postgresql://"
  "AUTH_SECRET|yes|Any long random text. Leave empty to generate one"
  "RAZORPAY_KEY_ID|no|Razorpay → Account & Settings → API Keys (rzp_live_…)"
  "RAZORPAY_KEY_SECRET|yes|Razorpay → API Keys. Shown only when generated; regenerate if you no longer have it"
  "RAZORPAY_WEBHOOK_SECRET|yes|The secret you typed in Razorpay → Webhooks (set a new one there if unsure)"
  "ADMIN_EMAILS|no|Admin sign-in email(s), comma separated"
  "ADMIN_ACCESS_CODE|yes|Your admin access code (12+ characters)"
  "META_CAPI_ACCESS_TOKEN|yes|Meta Events Manager → YoureIn Website → Settings → Conversions API → Generate access token"
  "CRON_SECRET|yes|Leave empty to generate one"
  "GOOGLE_CLIENT_ID|no|Only if Google sign-in is used (Google Cloud → Credentials). Leave empty otherwise"
  "GOOGLE_CLIENT_SECRET|yes|Only if Google sign-in is used"
  "RESEND_API_KEY|yes|Only if password-reset emails are set up (Resend). Leave empty otherwise"
  "EMAIL_FROM|no|Only with Resend, e.g. YoureIn <hello@yourein.in>"
)
# public settings that are built into the pages
PUBLIC_DEFAULTS="NEXT_PUBLIC_SITE_URL=https://www.yourein.in
NEXT_PUBLIC_PRICE_INR=999
NEXT_PUBLIC_META_PIXEL_ID=1651564513290710"

current="$("${SSH[@]}" 'sudo touch /opt/yourein/.env; sudo cat /opt/yourein/.env')"
has() { printf '%s\n' "$current" | grep -q "^$1=."; }
only="${1:-}"
updates=""
while IFS= read -r line; do k="${line%%=*}"; has "$k" || updates+="$line"$'\n'; done <<< "$PUBLIC_DEFAULTS"

for row in "${SETTINGS[@]}"; do
  IFS='|' read -r name secret hint <<< "$row"
  [[ -n "$only" && "$only" != "$name" ]] && continue
  state=$(has "$name" && echo "currently set" || echo "not set")
  echo; echo "$name ($state)"; echo "  $hint"
  if [[ "$secret" == "yes" ]]; then read -r -s -p "  value: " v; echo; else read -r -p "  value: " v; fi
  if [[ -z "$v" && ( "$name" == "AUTH_SECRET" || "$name" == "CRON_SECRET" ) ]] && ! has "$name"; then v="$(openssl rand -base64 36 | tr -d '\n')"; echo "  (generated)"; fi
  [[ -n "$v" ]] && updates+="$name=$v"$'\n'
done

[[ -z "$updates" ]] && { echo "Nothing changed."; exit 0; }
# merge on the server: replace keys that are given, keep everything else
printf '%s' "$updates" | "${SSH[@]}" 'set -e; new=$(mktemp); cat > "$new"
  sudo cp /opt/yourein/.env /opt/yourein/.env.bak
  keys=$(cut -d= -f1 "$new" | paste -sd"|" -)
  { sudo grep -vE "^($keys)=" /opt/yourein/.env || true; cat "$new"; } | sudo tee /opt/yourein/.env.new >/dev/null
  sudo mv /opt/yourein/.env.new /opt/yourein/.env && sudo chmod 600 /opt/yourein/.env && rm -f "$new"'
echo; echo "Saved on the server. Apply with: deploy/oracle/deploy.sh"
