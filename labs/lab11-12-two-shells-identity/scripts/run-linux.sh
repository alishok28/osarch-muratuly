#!/usr/bin/env bash
# Collects the Lab 12 evidence on Linux: before, onboarding, after, diff, second run.
# Usage: ./run-linux.sh <username> "<Full Name>"
set -Eeuo pipefail
trap 'echo "Error: line $LINENO, command: $BASH_COMMAND" >&2' ERR
export LC_ALL=C.UTF-8

if (( $# != 2 )); then
    echo "Usage: $0 <username> \"<Full Name>\"" >&2
    exit 1
fi
username=$1
full_name=$2
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
evidence="$here/../evidence"
mkdir -p "$evidence"

if getent passwd "$username" >/dev/null; then
    echo "User '$username' already exists, so a 'before' state cannot be captured. Use another username." >&2
    exit 1
fi

capture() {
    echo "# captured: $(date '+%F %T %Z') on $(hostname)"
    echo '$ cut -d: -f1,3,4,5,6,7 /etc/passwd | sort'
    cut -d: -f1,3,4,5,6,7 /etc/passwd | sort
    echo '$ getent group | sort'
    getent group | sort
    echo '$ ls -ld /home/* /srv/*'
    ls -ld /home/* /srv/* 2>&1 || true
    echo "\$ id $username"
    id "$username" 2>&1 || true
    echo "\$ sudo chage -l $username"
    sudo env LC_ALL=C chage -l "$username" 2>&1 || true
}

sudo -v
capture > "$evidence/linux-before.txt"
sudo "$here/onboard.sh" "$username" "$full_name"
capture > "$evidence/linux-after.txt"
diff -u "$evidence/linux-before.txt" "$evidence/linux-after.txt" > "$evidence/linux-diff.txt" || true

{
    echo '=== Linux: second run with the same input ==='
    echo "\$ sudo ./onboard.sh $username \"$full_name\""
    code=0
    sudo "$here/onboard.sh" "$username" "$full_name" 2>&1 </dev/null || code=$?
    echo "exit code: $code"
} > "$evidence/second-run-linux.txt"

echo
cat "$evidence/linux-diff.txt"
echo
cat "$evidence/second-run-linux.txt"
