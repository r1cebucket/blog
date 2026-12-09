# covfefe

> Despite the constant negative press covfefe

Personal blog built with Hugo and the PaperMod theme. Live at <https://covfefe.magicno.de/>.

## Stack

| Piece | What it is |
|---|---|
| Static site generator | Hugo 0.172.0, extended build in CI (amd64) |
| Theme | [PaperMod](https://github.com/adityatelange/hugo-PaperMod), mounted as a git submodule |
| Build and deploy | GitHub Actions builds the site, then rsync to a self-hosted server at `/srv/blog` |
| Hosting | Dockerized Caddy on that server, Let's Encrypt certificates issued automatically |
| DNS | `covfefe.magicno.de`, managed by Cloudflare |

## Repository layout

| Path | Purpose |
|---|---|
| `hugo.toml` | Site config: baseURL, menus, PaperMod params |
| `content/` | Posts as Markdown with front matter |
| `archetypes/` | Templates used by `hugo new` |
| `themes/PaperMod` | Theme, tracked as a submodule pointer |
| `deploy/` | Server-side Caddy config and deployment notes |
| `.github/workflows/deploy.yml` | Build and distribution pipeline on push to `main` |
| `public/` | Build output, never committed |

## Running locally

```bash
git clone --recurse-submodules https://github.com/r1cebucket/blog.git
cd blog
hugo server -D
```

`--recurse-submodules` is required: the theme is a submodule, and without it you get an unstyled site with no error from Hugo.

## Writing a post

```bash
hugo new content posts/my-post.md
```

Posts with `draft = true` appear under `hugo server -D` but are left out of the build. Flip `draft` to `false` before publishing.

## Build and release

```bash
hugo --gc --minify
```

Output goes to `public/`, which is for local preview only and excluded by `.gitignore`. Publishing means pushing to `main`:

```bash
git add -A
git commit -m "post: ..."
git push
```

Actions then installs Hugo, builds the site, and `rsync --delete`s it to the server. Server directory setup, secrets, and the Caddy/Cloudflare certificate sequence are documented in [deploy/README.md](deploy/README.md).
