FROM ubuntu:26.04

# Set common environment variables
ENV DEBIAN_FRONTEND=noninteractive

ENV LANG=en_US.UTF-8
ENV LANGUAGE=en_US.UTF-8

# Password for ssh
ENV USER_PASSWORD=123456

SHELL ["/bin/bash", "-o", "pipefail", "-c"]


# Install core
# The base image drops /usr/share/doc; byobu's F1 help reads its help.<backend>.txt from there.
RUN echo 'path-include=/usr/share/doc/byobu/*' > /etc/dpkg/dpkg.cfg.d/zz-byobu-docs \
    && apt-get update && apt-get -y upgrade \
    && apt-get install -y openssh-server \
    # Utils
    && apt-get install -y mc htop iotop ncdu tar zip nano vim bash sudo sed fzf wget ca-certificates curl unzip gnupg fzf tmux build-essential git ninja-build gettext cmake lazygit fd-find ripgrep tree-sitter-cli neovim gh age byobu fastfetch \
    # Net utils
    && apt-get install -y iputils-ping traceroute telnet dnsutils iperf nmap

# Install Extras
RUN mkdir -p /etc/apt/keyrings \
    && curl -fsSL https://repo.charm.sh/apt/gpg.key | gpg --dearmor -o /etc/apt/keyrings/charm.gpg \
    && echo "deb [signed-by=/etc/apt/keyrings/charm.gpg] https://repo.charm.sh/apt/ * *" | tee /etc/apt/sources.list.d/charm.list \
    && sudo apt update && sudo apt install -y gum eza bat

# Dev tooling for agent runs: PostgreSQL 16 (PGDG), Chromium/Playwright shared libs and fonts.
# Without fonts Chromium dies right after a page loads ("SkFontMgr_FontConfigInterface ... Not implemented").
# The postgres service is NOT started; use `pg-dev` (deploy/scripts/pg-dev.sh).
RUN install -d /usr/share/postgresql-common/pgdg \
    && curl -fsSL https://www.postgresql.org/media/keys/ACCC4CF8.asc -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc \
    && . /etc/os-release \
    && echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt ${VERSION_CODENAME}-pgdg main" > /etc/apt/sources.list.d/pgdg.list \
    && apt-get update \
    && apt-get install -y postgresql-16 postgresql-client-16 \
        fontconfig fonts-liberation fonts-dejavu-core \
        libnss3 libnspr4 libatk1.0-0t64 libatk-bridge2.0-0t64 libxcomposite1 libxdamage1 libxfixes3 libxrandr2 \
        libgbm1 libxkbcommon0 libasound2t64 libatspi2.0-0t64 libxrender1 libdrm2 libxi6 libxres1 \
    && rm -rf /var/lib/apt/lists/*

# Deleting keys
RUN rm -rf /etc/ssh/ssh_host_dsa* /etc/ssh/ssh_host_ecdsa* /etc/ssh/ssh_host_ed25519* /etc/ssh/ssh_host_rsa*

# Config SSH
RUN sed -ri "s|^#PermitRootLogin|PermitRootLogin|" /etc/ssh/sshd_config \
    && sed -i "s|PermitRootLogin without-password|PermitRootLogin yes|" /etc/ssh/sshd_config \
    && sed -i "s|PermitRootLogin prohibit-password|PermitRootLogin yes|" /etc/ssh/sshd_config \
    && sed -ri "s|^#?PermitRootLogin\s+.*|PermitRootLogin no|" /etc/ssh/sshd_config \
    && sed -ri "s|^#PasswordAuthentication|PasswordAuthentication|" /etc/ssh/sshd_config \
    && sed -ri "s|^PasswordAuthentication no|PasswordAuthentication yes|" /etc/ssh/sshd_config \
    && sed -ri "s|UsePAM yes|#UsePAM yes|g" /etc/ssh/sshd_config

# Cleaning
RUN apt-get clean autoclean -y \
    && apt-get autoremove -y \
    # Keep /var/lib/dpkg (apt-get install needs its database); only drop the package lists and caches.
    && rm -rf /var/lib/apt/lists/* /var/cache/apt/* \
    && rm -rf /var/log/* \
    && rm -rf /tmp/* \
    && rm -rf /var/tmp/* \
    #    && rm -rf /usr/share/doc/ \
    #    && rm -rf /usr/share/man/ \
    && rm -rf $HOME/.cache


# Install Superfile
RUN bash -c "$(curl -sLo- https://superfile.dev/install.sh)"

# Install Starship with yes
RUN curl -sS https://starship.rs/install.sh | sh -s -- --yes

# Install UV
RUN curl -LsSf https://astral.sh/uv/install.sh | sh

RUN curl https://mise.run | MISE_INSTALL_PATH=/usr/local/bin/mise sh

#Install Zoxide
RUN curl -sSfL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | sh -s - --bin-dir /usr/local/bin/


# Create a non-root user
RUN echo "ubuntu ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/ubuntu \
    && chmod 0440 /etc/sudoers.d/ubuntu

#RUN useradd -rm -d /home/ubuntu -s /bin/bash -g root -G sudo ubuntu
RUN echo 'ubuntu:ubuntu' | chpasswd

#Create the home structure
COPY deploy/home-scripts /home/ubuntu
RUN chown -R ubuntu:ubuntu /home/ubuntu

# Seed config for the named volumes (Docker copies this in when a volume is first created)
COPY --chown=ubuntu:ubuntu config/claude /home/ubuntu/.claude
COPY --chown=ubuntu:ubuntu config/nvim /home/ubuntu/.config/nvim

USER ubuntu
WORKDIR /home/ubuntu
RUN source .bashrc

# Prepare SSH configuration
RUN mkdir -p /home/ubuntu/.ssh \
    && chmod 700 /home/ubuntu/.ssh \
    && touch /home/ubuntu/.ssh/known_hosts

# Public keys allowed to log in as ubuntu (password login still works)
COPY --chown=ubuntu:ubuntu --chmod=600 config/ssh/authorized_keys /home/ubuntu/.ssh/authorized_keys

# Preload GitHub host keys (non-interactive Git usage)
RUN ssh-keyscan -T 5 github.com 2>/dev/null >> /home/ubuntu/.ssh/known_hosts || true

#RUN git clone https://github.com/LazyVim/starter /home/ubuntu/.config/nvim \
#    && rm -rf /home/ubuntu/.config/nvim/.git

RUN mise use -g node
RUN mise use -g go
RUN mise use -g python
RUN mise use -g rust
# Node 26 has no corepack, so pnpm comes from mise
RUN mise use -g pnpm

# Install Claude Code (native installer, lands in ~/.local/bin)
RUN curl -fsSL https://claude.ai/install.sh | bash

RUN /home/ubuntu/.cargo/bin/cargo install --locked --git https://github.com/asciinema/asciinema
RUN mkdir -p /home/ubuntu/workspace

USER root

COPY deploy/scripts/issue-worker.sh /usr/local/bin/issue-worker.sh
RUN chmod +x /usr/local/bin/issue-worker.sh
COPY deploy/scripts/pg-dev.sh /usr/local/bin/pg-dev
RUN chmod +x /usr/local/bin/pg-dev

COPY deploy/entrypoint /
RUN chmod +x /entrypoint.sh

EXPOSE 22/tcp
ENTRYPOINT ["/entrypoint.sh"]
CMD ["/usr/sbin/sshd", "-D"]
