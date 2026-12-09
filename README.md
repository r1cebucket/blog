# covfefe

> Despite the constant negative press covfefe

Personal blog built with Hugo and the PaperMod theme. Live at <https://covfefe.magicno.de/>.

## Stack

| Piece | What it is |
|---|---|
| Static site generator | Hugo 0.172.0, extended build in CI (amd64) |
| Theme | [PaperMod](https://github.com/adityatelange/hugo-PaperMod), mounted as a git submodule |
| Build | GitHub Actions builds on tag push and attaches a static tarball to a GitHub Release |
| Deployment | Manual: download the release tarball, extract over `/srv/blog` on the server |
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
| `.github/workflows/release.yml` | Builds and publishes the static tarball on tag push |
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

## Releasing

```bash
hugo --gc --minify          # local check, output in public/ (gitignored)
git tag v0.1.0
git push origin v0.1.0
```

Pushing a `v*` tag triggers Actions, which builds the site and attaches `blog-static.tar.gz` plus a `.sha256` file to the release. Workflow dispatch (`Run workflow`) does the same with a `manual-<timestamp>` tag when you don't want to cut a version.

Deployment is manual and lives in [deploy/README.md](deploy/README.md): download the tarball, verify the checksum, rsync it into `/srv/blog`.
