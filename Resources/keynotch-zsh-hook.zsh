# KeyNotch Terminal Command Notifier (zsh)
# Add to ~/.zshrc:
#   source ~/.keynotch/keynotch-zsh-hook.zsh
#
# Automatically notifies KeyNotch Dynamic Island whenever a terminal command
# runs for >= KEYNOTCH_MIN_DURATION seconds (default: 10s).
# Also provides `keynotch-notify <message>` for manual alerts.

: "${KEYNOTCH_MIN_DURATION:=10}"

keynotch-notify() {
    local msg="${1:-Done}"
    local code="${2:-0}"
    local dur="${3:-0}"
    mkdir -p "$HOME/.keynotch"
    # Escape double quotes and backslashes for valid JSON
    msg="${msg//\\/\\\\}"
    msg="${msg//\"/\\\"}"
    printf '{"command":"%s","exitCode":%d,"duration":%d,"ts":%d}\n' \
        "$msg" "$code" "$dur" "$(date +%s)" > "$HOME/.keynotch/command-notify.json.tmp" \
        && mv -f "$HOME/.keynotch/command-notify.json.tmp" "$HOME/.keynotch/command-notify.json"
}

__keynotch_preexec() {
    __keynotch_cmd="$1"
    __keynotch_start=$SECONDS
}

__keynotch_precmd() {
    local exit_code=$?
    if [[ -n "$__keynotch_start" && -n "$__keynotch_cmd" ]]; then
        local elapsed=$(( SECONDS - __keynotch_start ))
        if (( elapsed >= KEYNOTCH_MIN_DURATION )); then
            # Skip interactive editors/shells
            case "${__keynotch_cmd%% *}" in
                vim|nvim|nano|less|man|top|htop|ssh|tmux|screen|claude|codex) ;;
                *) keynotch-notify "$__keynotch_cmd" "$exit_code" "$elapsed" ;;
            esac
        fi
    fi
    unset __keynotch_cmd __keynotch_start
}

autoload -Uz add-zsh-hook
add-zsh-hook preexec __keynotch_preexec
add-zsh-hook precmd __keynotch_precmd
