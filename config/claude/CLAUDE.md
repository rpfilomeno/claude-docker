# Container notes for Claude Code runs

You run inside the `claude-docker` image (Ubuntu 26.04, user `ubuntu`, passwordless `sudo`). No Docker daemon is available inside it.

- **Packages:** `sudo apt-get install -y <pkg>` works. On an older image that lacks `/var/lib/dpkg`, use `apt-get download <pkg>` and `dpkg -x <deb> <dir>` into a scratch dir, then set `LD_LIBRARY_PATH` / `PATH`.
- **Postgres 16:** `pg-dev start` creates and starts a throwaway cluster on `127.0.0.1:55432` (user `postgres`, password `dev`) and prints the URL; `pg-dev stop` stops it. Nothing runs by default.
- **Node tooling:** node, go, python and rust come from `mise`. `pnpm` is a mise tool (Node 26 has no corepack).
- **Browsers:** Chromium needs fonts and shared libs; they are installed. For Playwright run `pnpm exec playwright install chromium`. If Chromium dies right after a page loads with `SkFontMgr_FontConfigInterface ... Not implemented`, fonts or fontconfig are missing.
- **Git:** work in a separate worktree (`git worktree add ../<repo>-<task> -b <branch>`), not in a checkout a host tool manages. Uncommitted edits to tracked files in a managed checkout were reset several times in one session (the reflog showed `reset: moving to origin/main` that no command of ours made; cause not found). Save `git diff > <scratch>/<task>.patch` after each step.
- **Long Unix socket paths:** Postgres sockets must be under 107 bytes; keep them in `/tmp`, not in a deep scratch dir.
