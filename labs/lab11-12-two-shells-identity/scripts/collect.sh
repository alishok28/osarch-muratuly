#!/usr/bin/env bash
# Runs on the Mac: starts the Lab 12 onboarding in the Ubuntu guest and
# collects the Lab 11 and Lab 12 files from the guests into this folder.
# Usage: ./collect.sh [ubuntu-login@address]
set -Eeuo pipefail
trap 'echo "Error: line $LINENO, command: $BASH_COMMAND" >&2' ERR

host=${1:-alishok@172.16.255.129}
new_user="asel-test"
new_name="Asel Test"
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
evidence="$here/../evidence"
mkdir -p "$evidence"

# One shared SSH connection, so the Ubuntu password is asked only once
socket_dir=$(mktemp -d /tmp/lab12.XXXXXX)
opts=(-o "ControlPath=$socket_dir/s" -o ServerAliveInterval=15)
cleanup() {
    ssh "${opts[@]}" -O exit "$host" 2>/dev/null || true
    rm -rf "$socket_dir"
}
trap cleanup EXIT

echo "== 1/4 Connecting to $host (Ubuntu password)"
if ! ssh "${opts[@]}" -o ControlMaster=yes -o ConnectTimeout=10 -fN "$host"; then
    echo "Cannot connect. Check that the Ubuntu VM is running and its address with: ip -4 a" >&2
    exit 1
fi

echo "== 2/4 Copying the Lab 11 files"
fetch() {
    if ! scp -q "${opts[@]}" "$host:$1" "$2"; then
        echo "Missing in the Ubuntu guest: $1" >&2
        exit 1
    fi
}
for name in tool.sh tool.ps1; do
    fetch "lab11/scripts/$name" "$here/"
done
for name in session-powershell session-bash bad-input-handling shellcheck-clean \
            scheduled-run-proof who-apparmor find-permission-denied tool-broken; do
    fetch "lab11/evidence/$name.txt" "$evidence/"
done

echo "== 3/4 Onboarding '$new_user' on Ubuntu"
ssh "${opts[@]}" "$host" 'mkdir -p lab12/scripts lab12/evidence'
scp -q "${opts[@]}" "$here/onboard.sh" "$here/run-linux.sh" "$here/onboard.ps1" "$here/run-windows.ps1" "$host:lab12/scripts/"
if ssh "${opts[@]}" "$host" 'test -s lab12/evidence/second-run-linux.txt'; then
    echo "Already done earlier, using the existing evidence."
else
    echo "sudo asks for your Ubuntu password again. Then enter a NEW temporary password twice (12+ characters)."
    ssh -t "${opts[@]}" "$host" "chmod +x lab12/scripts/*.sh && lab12/scripts/run-linux.sh '$new_user' '$new_name'"
fi

echo
echo "== 4/4 Now run the three Windows commands, then come back here."
read -r -p "Press Enter when the last scp in Windows shows 100%: "
for name in linux-before linux-after linux-diff second-run-linux \
            windows-before windows-after windows-diff second-run-windows; do
    fetch "lab12/evidence/$name.txt" "$evidence/"
done
{
    cat "$evidence/second-run-linux.txt"
    echo
    cat "$evidence/second-run-windows.txt"
} > "$evidence/second-run-refusal.txt"

echo
echo "Done. All files are in: $(cd "$evidence/.." && pwd)"
ls "$here" "$evidence"
