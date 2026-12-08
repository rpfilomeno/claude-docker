# Claude Docker

This project provides a secure, isolated Docker environment designed for running **Claude Code** agents. It features a fully-featured development environment accessible remotely via **OpenSSH** over a secure **Tailscale** VPN mesh network.

## 🚀 Features

*   **Secure Isolation**: Runs in a self-contained container based on Ubuntu, so an agent mistake stays inside the container.
*   **Remote Access**: Accessible securely from anywhere via Tailscale, no ports opened on the public internet.
*   **Persistent Configuration**: Your workspace and Claude configuration (settings, skills, credentials, session history) are persisted across restarts.
*   **GPU Support**: Pre-configured for NVIDIA GPU acceleration.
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
    #ANTHROPIC_API_KEY=sk-ant-xxxx                 # Optional, only if you pay per API key
    ```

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

5.  **Log in to Claude Code:**
    Inside the container, run:

    ```bash
    claude
    ```

    With no `ANTHROPIC_API_KEY` set, Claude Code prints a login URL. Open it in the browser on your own machine, approve, and paste the code back into the terminal. If you set `ANTHROPIC_API_KEY`, that key is used instead.

## ⚙️ Claude Code Configuration

Everything Claude Code writes lives under `/home/ubuntu/.claude`, which is mounted from `./config/claude`. `CLAUDE_CONFIG_DIR` is already exported in `~/.bashrc` so `.claude.json` is persisted there too.

Common files in that directory:

*   `settings.json` - user settings, permissions, environment variables.
*   `CLAUDE.md` - user-level instructions loaded in every session.
*   `skills/<name>/SKILL.md` - user-level skills. A `stop-slop` writing skill ships as an example.
*   `.credentials.json` - login tokens. Git-ignored, back it up if you care about the session.

To update Claude Code inside the running container:

```bash
claude update
```

Rebuilding the image (`docker compose build --pull`) installs the latest release.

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

## 📂 Volume Mappings

The following directories are mapped to the host to ensure data persistence:

*   `./workspace` -> `/home/ubuntu/workspace`: Main working directory.
*   `./config/claude` -> `/home/ubuntu/.claude`: Claude Code configuration, skills and login.
*   `./config/nvim` -> `/home/ubuntu/.config/nvim`: Neovim configuration.
