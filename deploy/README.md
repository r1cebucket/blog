# Deployment

## What this setup does

GitHub Actions builds the Hugo site → rsync to `/srv/blog` on the server → Caddy in a container serves `covfefe.magicno.de`.

## One-time server setup

```bash
sudo mkdir -p /srv/blog && sudo chown $USER:$USER /srv/blog
```

Upload `deploy/` to the server, then start the container:

```bash
docker compose up -d
```

## Deploy key

Generate a key pair locally:

```bash
ssh-keygen -t ed25519 -C "gha-blog" -f blog_deploy -N ""
```

- Append `blog_deploy.pub` to `~/.ssh/authorized_keys` on the server
- Put the full text of the private key `blog_deploy` into the GitHub secret `SSH_KEY`

## GitHub secrets

| Name | Value |
| --- | --- |
| `SSH_HOST` | server address |
| `SSH_USER` | SSH user |
| `SSH_PORT` | SSH port |
| `SSH_KEY` | full private key |
| `DEPLOY_PATH` | `/srv/blog` |

## Using an existing Caddy container

If Caddy already runs on the server and holds ports 80/443, do not run the compose file in this directory — it will conflict on ports. Instead:

1. Add `- /srv/blog:/srv/blog:ro` to the `volumes:` list of the caddy service in your existing compose file
2. Append the site block from `deploy/Caddyfile` to the end of your existing Caddyfile
3. Reload the config: `docker compose exec caddy caddy reload --config /etc/caddy/Caddyfile`

The `docker-compose.yml` in this directory is only for servers that do not run Caddy yet.

## Cloudflare DNS

Add an A record for `covfefe` pointing at the server's public IP. **Start with the proxy off (DNS only)** so Caddy can obtain a Let's Encrypt certificate over HTTP-01. Once HTTPS works, enable the proxy and set the SSL/TLS mode to Full (strict).

## Troubleshooting

- `rsync` reports `mkpath` is unsupported → the server's rsync is older than 3.2.3; drop `--mkpath` and create the target directory yourself
- Caddy cannot obtain a certificate → check that port 80 is reachable and that the record is DNS-only
- The container cannot read the files → check `/srv/blog` permissions and the mount path
