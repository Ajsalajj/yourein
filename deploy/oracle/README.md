# YoureIn on Oracle Cloud

YoureIn runs as a Docker container on the Oracle Cloud server (`130.210.19.135`, Ubuntu, Mumbai) next to the other apps on that server.
The database stays on **Neon**; only the website runs here.

```
internet ──► edge-caddy (/opt/proxy: HTTPS for every app on the server)
                 │  yourein.in, www.yourein.in, yourein.130-210-19-135.sslip.io
                 ▼
            yourein-web (/opt/yourein, port 3000) ──► Neon Postgres
            yourein-cron  (daily /api/meta/flush, replaces Vercel Cron)
```

## Everyday commands (from your Mac, in this repo)

| Task | Command |
|---|---|
| Publish the current code | `deploy/oracle/deploy.sh` |
| Enter or change settings (secrets) | `deploy/oracle/set-secrets.sh` (or `… set-secrets.sh RAZORPAY_KEY_SECRET` for one) |
| See logs | `ssh -i ~/.ssh/apex_oracle ubuntu@130.210.19.135 'sudo docker logs --tail 100 yourein-web'` |
| Restart | `ssh -i ~/.ssh/apex_oracle ubuntu@130.210.19.135 'cd /opt/yourein && sudo docker compose restart web'` |

`deploy.sh` copies the checkout (never `.env` files), builds the image on the server (about 2–3 minutes) and waits until the site answers.
Settings live only in `/opt/yourein/.env` on the server (mode 600). `NEXT_PUBLIC_*` values are built into the pages, so run `deploy.sh` after changing them.

## Settings

The same names as in `.env.example`: `DATABASE_URL`, `AUTH_SECRET`, `NEXT_PUBLIC_SITE_URL`, `NEXT_PUBLIC_PRICE_INR`, `RAZORPAY_KEY_ID`,
`RAZORPAY_KEY_SECRET`, `RAZORPAY_WEBHOOK_SECRET`, `ADMIN_EMAILS`, `ADMIN_ACCESS_CODE`, `NEXT_PUBLIC_META_PIXEL_ID`, `META_CAPI_ACCESS_TOKEN`,
`CRON_SECRET`, and optionally `GOOGLE_CLIENT_ID/SECRET`, `RESEND_API_KEY`, `EMAIL_FROM`. Without `DATABASE_URL` the site falls back to a
temporary database inside the container: fine for a smoke test, never for customers.

## Domain

`yourein.in` DNS is at GoDaddy. To serve the site from this server:
1. GoDaddy → DNS: `A @ → 130.210.19.135` and `CNAME www → yourein.in` (or `A www → 130.210.19.135`). Remove the old Vercel records.
2. The `yourein.in, www.yourein.in` block in `/opt/proxy/Caddyfile` then gets certificates automatically.

Webhooks and sign-in redirects keep working unchanged because the domain does not change
(`https://www.yourein.in/api/pay/webhook`, `https://www.yourein.in/api/auth/google/callback`).

## Switching back to Vercel

Point the GoDaddy records back to Vercel (`A @ → 76.76.21.21`, `CNAME www → cname.vercel-dns.com`). The Vercel project is untouched.
