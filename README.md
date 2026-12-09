# Claude Docker

This project provides a secure, isolated Docker environment designed for running **Claude Code** agents. It features a fully-featured development environment accessible remotely via **OpenSSH** over a secure **Tailscale** VPN mesh network.

## 🚀 Features

*   **Secure Isolation**: Runs in a self-contained container based on Ubuntu, so an agent mistake stays inside the container.
*   **Issue Worker**: Optionally lets Claude pick up GitHub issues in `~/workspace` and open pull requests for them.
*   **Remote Access**: Accessible securely from anywhere via Tailscale, no ports opened on the public internet.
*   **Persistent Configuration**: Your workspace and Claude configuration (settings, skills, credentials, session history) live in Docker volumes and survive restarts and rebuilds.
*   **Rich Tooling**: Comes pre-loaded with a modern suite of CLI tools and development runtimes.

## 🛠️ Getting Started

### Prerequisites

*   [Docker](https://docs.docker.com/get-docker/) installed on your host machine.
*   A [Tailscale](https://tailscale.com/) account and an auth key.

### Installation & Usage

1.  **Clone the repository:**
    ```bash
    git clone <repository-url>
    cd claude-docker
    ```

2.  **Configure Environment Variables:**
    Create a `.env` file in the root directory (or set these variables in your shell) with your secrets:

    ```bash
    TAILSCALE_AUTHKEY=tskey-auth-xxxxx-xxxxxxxxx  # Your Tailscale Auth Key
    USER_PASSWORD=secretpassword                  # Password for the 'ubuntu' user
    TZ=Asia/Manila                                # Your timezone
    ```

    No API key is used: Claude Code logs in with your Claude account (Pro, Max, Team or Enterprise seat).

3.  **Start the Container:**
    Run the following command to bring up the environment:

    ```bash
    docker compose up -d
    ```

4.  **Connect via SSH:**
    Once running, the machine will appear in your Tailscale network as `claude`. You can SSH into it:

    ```bash
    ssh ubuntu@claude
    ```
    *(Or use the Tailscale IP address directly if DNS is not configured)*

    Public keys in `config/ssh/authorized_keys` are baked into the image, so those keys log in without the password (password login still works). Replace it with your own `id_ed25519.pub` before building.

5.  **Log in with your Claude account:**
    Inside the container, as `ubuntu`, run:

    ```bash
    claude
    ```

    Pick the Claude account / subscription option (not Console or API key). Claude Code prints a URL: open it in the browser on your own machine, approve, and paste the code back into the terminal. `/status` inside the session shows the account, organization and plan.

    On a **Team** plan an Owner must first allow Claude Code in [admin settings](https://claude.ai/admin-settings/claude-code). Without that, login fails with `oauth_org_not_allowed` and no local setting can override it.

    The login is stored in the `claude-config` volume and is shared by SSH sessions and the issue worker.

## ⚙️ Claude Code Configuration

Everything Claude Code writes lives under `/home/ubuntu/.claude`, a Docker named volume (`claude-docker_claude-config`). `CLAUDE_CONFIG_DIR` is already exported in `~/.bashrc` so `.claude.json` is persisted there too.

Common files in that directory:

*   `settings.json` - user settings, permissions, environment variables.
*   `CLAUDE.md` - user-level instructions loaded in every session.
*   `skills/<name>/SKILL.md` - user-level skills. A `stop-slop` writing skill ships as an example.
*   `.credentials.json` - login tokens.

Edit them inside the container (`ssh ubuntu@claude`, then `nvim ~/.claude/settings.json`), or copy files in and out:

```bash
docker cp claude:/home/ubuntu/.claude/settings.json .
docker cp settings.json claude:/home/ubuntu/.claude/
docker cp claude:/home/ubuntu/.claude/.credentials.json .   # back up the login
```

To update Claude Code inside the running container:

```bash
claude update
```

Rebuilding the image (`docker compose build --pull`) installs the latest release.

## 🤖 Working GitHub Issues Automatically

Set a repository and a token in `.env`:

```bash
GITHUB_REPO=owner/name
GITHUB_TOKEN=ghp_xxxxxxxx        # classic token with `repo` scope, or fine-grained with Issues + Contents + Pull requests
CLAUDE_ISSUE_INTERVAL=600        # seconds between checks
```

`GITHUB_TOKEN` needs read/write on **Issues** (list, comment, label), **Contents** (clone, push) and **Pull requests**. That is the same access needed to push a branch and open a PR by hand. On an org repo, a fine-grained token must be approved by the org, and a classic token must be SSO-authorized (token settings → Configure SSO → Authorize). Orgs that block personal access tokens cannot use the worker at all, and a repo you can only fork does not work either — the worker pushes to `GITHUB_REPO`.

Then recreate the container:

```bash
docker compose up -d --force-recreate
```

The worker starts from the entrypoint, clones the repo into `~/workspace/<name>`, and every interval takes one open issue that has neither `claude-processed` nor `claude-failed`, then runs Claude Code on it non-interactively (`claude -p --permission-mode bypassPermissions`, which is acceptable because of the container isolation). Claude branches to `claude/issue-<n>`, commits, pushes and opens a PR whose body contains `Closes #<n>`.

Afterwards the issue gets a link comment and the `claude-processed` label, or `claude-failed` if no PR appeared. Labels are the queue: remove one to let the worker try again.

```bash
docker compose logs -f claude     # watch it work
```

You must be logged in first (the worker waits until `~/.claude/.credentials.json` exists), and the workspace clone is reset to the default branch before each attempt. Unset `GITHUB_REPO` and recreate to stop the worker. The worker reuses the same login and session directory as your SSH sessions, so a Team seat's usage limits apply to it too.

## 🧰 Included Tools

This environment is packed with tools to maximize productivity:

### Core & Shell
*   **Shell**: `bash` with `starship` prompt.
*   **Multiplexers**: `tmux`, `byobu`.
*   **Editors**: `neovim` (NVIM), `vim`, `nano`.
*   **File Managers**: `superfile`, `mc` (Midnight Commander).
*   **Navigation**: `zoxide` (smarter cd), `gum`.

### Development Runtimes (managed via `mise`)
*   **Node.js**
*   **Go**
*   **Python** (also with `uv`)
*   **Rust**
*   **Claude Code CLI** (official native installer)

### Utilities
*   **Search**: `fzf`, `rg` (ripgrep), `fd` (fd-find).
*   **Git**: `git`, `lazygit`, `gh` (GitHub CLI).
*   **System**: `htop`, `iotop`, `ncdu`, `fastfetch`.
*   **Archives**: `tar`, `zip`, `unzip`.
*   **Network**: `curl`, `wget`, `nmap`, `iperf`, `dnsutils`, `ping`.
*   **Modern Replacements**: `bat` (cat clone), `eza` (ls clone).
*   **Security**: `age`, `gnupg`, `openssh-server`.
*   **Build**: `build-essential`, `cmake`, `ninja-build`.

## 📂 Volumes

Nothing is bind-mounted from the host. All state lives in Docker named volumes:

*   `claude-docker_claude-workspace` -> `/home/ubuntu/workspace`: Main working directory.
*   `claude-docker_claude-config` -> `/home/ubuntu/.claude`: Claude Code configuration, skills and login.
*   `claude-docker_nvim-config` -> `/home/ubuntu/.config/nvim`: Neovim configuration.

Docker fills a volume from the image the first time the volume is created, so a fresh install already has the Neovim setup and the bundled skill. Later changes to `config/` and rebuilds do **not** reach an existing volume. To start over:

```bash
docker compose down -v   # deletes the volumes: workspace files and the Claude login included
```

To move project files in or out without a host mount:

```bash
docker cp ./my-project claude:/home/ubuntu/workspace/
docker cp claude:/home/ubuntu/workspace/my-project ./my-project
```
