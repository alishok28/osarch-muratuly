#!/usr/bin/env bash
set -Eeuo pipefail
trap 'echo "Error: line $LINENO, command: $BASH_COMMAND" >&2' ERR

show_disk() {
    df -h
}

show_largest() {
    local path
    read -r -p "Path: " path

    if [[ ! -d "$path" ]]; then
        echo "Directory '$path' not found. Enter an existing directory, for example /var/log." >&2
        return 0
    fi

    if ! find "$path" -type f -printf '%s\t%p\n' 2>/dev/null | sort -rn | sed -n '1,10p'; then
        echo "Warning: some directories in '$path' could not be read. Run with sudo to include them." >&2
    fi
}

show_logs() {
    journalctl -n 20 --no-pager
}

show_users() {
    w
}

# With an argument: run one action and exit (used by cron)
if (( $# > 0 )); then
    case "$1" in
        disk) show_disk ;;
        logs) show_logs ;;
        users) show_users ;;
        *) echo "Unknown action '$1'. Use: $0 disk, logs or users. Run without arguments for the menu." >&2
           exit 1 ;;
    esac
    exit 0
fi

while true; do
    printf '\n1) Disk usage\n2) Ten largest files\n3) Last 20 log entries\n4) Logged-on users\n0) Exit\n'
    read -r -p "Choose [0-4]: " choice || exit 0
    case "$choice" in
        1) show_disk ;;
        2) show_largest ;;
        3) show_logs ;;
        4) show_users ;;
        0) exit 0 ;;
        *) echo "Invalid choice '$choice'. Enter a number from 0 to 4." >&2 ;;
    esac
done
