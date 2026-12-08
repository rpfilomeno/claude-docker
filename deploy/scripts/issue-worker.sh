#!/bin/bash
# Fix GitHub issues with Claude Code, one at a time, inside ~/workspace.
# Started by entrypoint.sh only when GITHUB_REPO and GITHUB_TOKEN are set.
set -uo pipefail

: "${GITHUB_REPO:?GITHUB_REPO must be owner/name}"
: "${GITHUB_TOKEN:?GITHUB_TOKEN must be set}"

export GH_TOKEN="$GITHUB_TOKEN"
export CLAUDE_CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
# Compose exports an empty ANTHROPIC_API_KEY when .env has none; it would shadow the login.
[ -n "${ANTHROPIC_API_KEY:-}" ] || unset ANTHROPIC_API_KEY

INTERVAL="${CLAUDE_ISSUE_INTERVAL:-600}"
MAX_PER_CYCLE="${CLAUDE_ISSUE_MAX:-1}"
RUN_TIMEOUT="${CLAUDE_ISSUE_TIMEOUT:-3600}"
MODEL="${CLAUDE_ISSUE_MODEL:-}"
CLAUDE_BIN="$HOME/.local/bin/claude"
WORKSPACE="$HOME/workspace"
REPO_DIR="$WORKSPACE/${GITHUB_REPO#*/}"

log() { echo "[issue-worker $(date -u +%H:%M:%S)] $*"; }

logged_in() {
    [ -f "$CLAUDE_CONFIG_DIR/.credentials.json" ] || [ -n "${ANTHROPIC_API_KEY:-}" ]
}

ensure_labels() {
    gh label create claude-processed --repo "$GITHUB_REPO" --color 0e8a16 \
        --description "Claude opened a PR" --force >/dev/null
    gh label create claude-failed --repo "$GITHUB_REPO" --color b60205 \
        --description "Claude could not finish" --force >/dev/null
}

setup_repo() {
    local base
    base=$(gh repo view "$GITHUB_REPO" --json defaultBranchRef -q .defaultBranchRef.name) || return 1
    mkdir -p "$WORKSPACE"
    if [ -d "$REPO_DIR/.git" ]; then
        git -C "$REPO_DIR" fetch --all --prune &&
            git -C "$REPO_DIR" checkout -q "$base" &&
            git -C "$REPO_DIR" reset --hard "origin/$base"
    else
        gh repo clone "$GITHUB_REPO" "$REPO_DIR"
    fi || return 1
    git -C "$REPO_DIR" config user.name "claude-code"
    git -C "$REPO_DIR" config user.email "noreply@anthropic.com"
    gh auth setup-git
}

handle_issue() {
    local num="$1" title="$2" prompt url
    local model_args=()
    [ -n "$MODEL" ] && model_args=(--model "$MODEL")

    log "issue #$num: $title"
    gh issue view "$num" --repo "$GITHUB_REPO" --comments >"/tmp/issue-$num.md" || {
        log "could not read issue #$num"
        return
    }

    prompt="Work on GitHub issue #$num in $GITHUB_REPO. You are already inside a clone of the repository.

Issue:
$(cat "/tmp/issue-$num.md")

Steps:
1. Create and switch to branch claude/issue-$num from the current branch.
2. Implement what the issue asks, nothing more.
3. Run the project's existing tests or build to check your work.
4. Commit and push, referencing #$num in the commit message.
5. Open a pull request with: gh pr create --fill
   The PR body must contain 'Closes #$num'. Do not merge it.

If the issue cannot be handled in code, comment on it with:
  gh issue comment $num --repo $GITHUB_REPO --body '<why>'
and stop without opening a PR."

    (cd "$REPO_DIR" && timeout "$RUN_TIMEOUT" "$CLAUDE_BIN" -p "$prompt" \
        --permission-mode bypassPermissions "${model_args[@]}") ||
        log "claude run for #$num exited with $?"

    if url=$(gh pr view "claude/issue-$num" --repo "$GITHUB_REPO" --json url -q .url 2>/dev/null) && [ -n "$url" ]; then
        gh issue comment "$num" --repo "$GITHUB_REPO" --body "Opened $url" >/dev/null
        gh issue edit "$num" --repo "$GITHUB_REPO" --add-label claude-processed >/dev/null
        log "issue #$num done: $url"
    else
        gh issue edit "$num" --repo "$GITHUB_REPO" --add-label claude-failed >/dev/null
        log "issue #$num: no PR was opened, labeled claude-failed"
    fi
}

while true; do
    if ! logged_in; then
        log "not logged in to Claude Code, waiting ${INTERVAL}s"
        sleep "$INTERVAL"
        continue
    fi
    ensure_labels
    if ! setup_repo; then
        log "could not prepare $GITHUB_REPO, retrying in ${INTERVAL}s"
        sleep "$INTERVAL"
        continue
    fi

    # Labels double as the work queue: one issue per label-free open issue.
    gh issue list --repo "$GITHUB_REPO" --limit "$MAX_PER_CYCLE" \
        --search 'is:open -label:claude-processed -label:claude-failed' \
        --json number,title \
        --template '{{range .}}{{.number}}{{"\t"}}{{.title}}{{"\n"}}{{end}}' |
        while IFS=$'\t' read -r num title; do
            [ -n "$num" ] || continue
            handle_issue "$num" "$title"
        done

    sleep "$INTERVAL"
done
