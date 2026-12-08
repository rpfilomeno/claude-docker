# AGENTS.md

Single Docker image for running Claude Code in an isolated Ubuntu container, reached only over SSH on a Tailscale network. No application code, no tests, no CI — the deliverable is the image and the compose stack.

## What lives where

- `Dockerfile` — everything installed in the image, including Claude Code via `curl -fsSL https://claude.ai/install.sh | bash` (lands in `~/.local/bin`, already on `PATH`).
- `docker-compose.yml` — Tailscale sidecar owns the network; the `claude` service uses `network_mode: service:ts-sidecar`, so no host ports exist and the box is reachable only as `claude`.
- `deploy/home-scripts/` — copied into `/home/ubuntu` (`.bashrc`, `.profile`, fzf, mise config). `CLAUDE_CONFIG_DIR` is set in `.bashrc`.
- `deploy/entrypoint/entrypoint.sh` — sets the `ubuntu` password from `USER_PASSWORD`, then `exec`s sshd. Keep the `exec "$@"`.
- `deploy/scripts/issue-worker.sh` — optional GitHub issue worker; `entrypoint.sh` starts it as `ubuntu` via `runuser` when `GITHUB_REPO` and `GITHUB_TOKEN` are set.
- `config/claude/`, `config/nvim/` — **seed content only**, not live mounts (see below).

## Gotchas

- Config dirs are baked in with `COPY --chown=ubuntu:ubuntu` and surface as named volumes (`claude-config`, `nvim-config`, `claude-workspace`, actual names `claude-docker_*`). Docker copies image content into a volume on first creation. Editing `config/` does nothing to a container that already has its volume — rebuild **and** `docker compose down -v` (which also wipes workspace and login) to see the change.
- `.gitattributes` pins `*.sh`, `.bashrc`, `.profile`, `Dockerfile` to LF. Editing those on a Windows checkout with CRLF ends in a broken entrypoint in the image. Keep them LF.
- Auth is subscription-only by design: no API key is passed into the container. The login lives in `~/.claude/.credentials.json` inside the `claude-config` volume. Don't add an `ANTHROPIC_API_KEY` env var; it would override the seat login.
- On Team/Enterprise, an Owner must enable Claude Code in the org admin settings first, and org admins may restrict or disable seat access.
- `USER_PASSWORD` is applied on the first start of a container (guarded by `/.ispasswordset`); changing it in `.env` needs a recreate (`docker compose up -d --force-recreate`), not just a restart. The `ubuntu` value in `sample.env` is a placeholder.
- Base image is `ubuntu:26.04`; runtimes come from `mise use -g node|go|python|rust` and are installed as `ubuntu`, not root.
- The issue worker uses GitHub labels as its queue (`claude-processed`, `claude-failed`) and `git reset --hard` on `~/workspace/<repo>` each cycle, so never leave uncommitted work in that clone. `--permission-mode bypassPermissions` is deliberate there: the runner is headless and the container is the security boundary.

## Verifying changes

```bash
docker compose config --quiet        # requires TAILSCALE_AUTHKEY/USER_PASSWORD set, else warns
docker compose build                 # slow: apt + rust toolchain + asciinema compile
```

There is no lint or test suite. `.env` holds `TAILSCALE_AUTHKEY`, `USER_PASSWORD`, `TZ` and the optional worker settings (`GITHUB_REPO`, `GITHUB_TOKEN`); it is git-ignored and must stay that way.
