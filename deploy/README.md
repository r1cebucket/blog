# Deployment

## What this setup does

GitHub Actions builds the site and publishes `blog-static.tar.gz` as a GitHub Release. You download that tarball on the server and extract it into `/srv/blog`, where Caddy serves it.

This directory holds the server-side pieces:

| File | Purpose |
|---|---|
| `Caddyfile` | Site block for `covfefe.magicno.de` |
| `docker-compose.yml` | Standalone Caddy instance, for servers without one |

## One-time server setup

```bash
sudo mkdir -p /srv/blog && sudo chown $USER:$USER /srv/blog
```

Upload `deploy/` to the server and start Caddy (or wire the site block into an existing instance, see below):

```bash
docker compose up -d
```

## Deploying a release

Run on the server:

```bash
cd /tmp
base=https://github.com/r1cebucket/blog/releases/latest/download
curl -fLO "$base/blog-static.tar.gz"
curl -fLO "$base/blog-static.tar.gz.sha256"
sha256sum -c blog-static.tar.gz.sha256

rm -rf site && mkdir site
tar -xzf blog-static.tar.gz -C site
rsync -a --delete --chmod=D755,F644 site/ /srv/blog/
```

For a specific version, swap `latest/download` for `download/v0.1.0`.

Caddy serves plain files: the swap is visible immediately, no reload needed.

## Using an existing Caddy container

If Caddy already runs on the server and holds ports 80/443, do not run the compose file in this directory — it will conflict on ports. Instead:

1. Add `- /srv/blog:/srv/blog:ro` to the `volumes:` list of the caddy service in your existing compose file
2. Append the site block from `deploy/Caddyfile` to the end of your existing Caddyfile
3. Reload the config: `docker compose exec caddy caddy reload --config /etc/caddy/Caddyfile`

The `docker-compose.yml` in this directory is only for servers that do not run Caddy yet.

## Cloudflare DNS

Add an A record for `covfefe` pointing at the server's public IP. **Start with the proxy off (DNS only)** so Caddy can obtain a Let's Encrypt certificate over HTTP-01. Once HTTPS works, enable the proxy and set the SSL/TLS mode to Full (strict).

## Troubleshooting

- The tarball extracts but pages 404 → check Caddy's `root` and the compose volume both point at `/srv/blog`
- Caddy cannot obtain a certificate → check that port 80 is reachable and that the record is DNS-only
- `sha256sum -c` fails → the download was truncated; re-run the two `curl` commands
- Old files survive a deploy → `rsync` without `--delete` leaves them; the command above includes it

## Automatic updates (optional)

`scripts/deploy-from-release.sh` deploys the latest release into a target directory: it fetches only the release checksum, compares it with the one last deployed to that same directory, and downloads the tarball only when they differ.

```bash
sudo install -m 755 scripts/deploy-from-release.sh /usr/local/bin/blog-deploy.sh

sudo /usr/local/bin/blog-deploy.sh /srv/blog          # explicit target
cd /srv/blog && sudo /usr/local/bin/blog-deploy.sh    # or the current directory
```

Run it hourly. Cron runs with an unrelated working directory, so always pass the target explicitly:

```cron
17 * * * * root /usr/local/bin/blog-deploy.sh /srv/blog >> /var/log/blog-deploy.log 2>&1
```

State lives in `/var/lib/blog-deploy/state-<hash>.sha256`, one file per target directory, recording the checksum and the path it belongs to; delete it to force a redeploy. The target is treated as fully managed: any file not present in the release is removed. System paths (`/`, `/root`, `/home`, `/usr`, `/etc`, `/var`, `/srv`, `/tmp`, ...) are rejected outright, so a mistyped target cannot wipe a system directory.
