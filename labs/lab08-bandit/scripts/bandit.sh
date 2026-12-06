#!/usr/bin/env bash
# bandit.sh — connect to an OverTheWire Bandit level over SSH.
#
# Usage:   ./bandit.sh <level>
# Example: ./bandit.sh 5      -> ssh bandit5@bandit.labs.overthewire.org -p 2220
#
# The password is typed by hand at the SSH prompt. It is never stored here.

set -euo pipefail

readonly HOST="bandit.labs.overthewire.org"
readonly PORT=2220

usage() {
    echo "Usage: $(basename "$0") <level>" >&2
    echo "  <level>  Bandit level number, for example 0, 5 or 12" >&2
}

# 1. Exactly one argument is required.
if [[ $# -ne 1 ]]; then
    echo "Error: expected exactly one argument (the level number), got $#." >&2
    usage
    exit 1
fi

level="$1"

# 2. The argument must be a non-negative whole number.
if [[ ! "$level" =~ ^[0-9]+$ ]]; then
    echo "Error: '$level' is not a level number. Use digits only, for example: 5" >&2
    usage
    exit 1
fi

# 3. Force base 10, so "05" becomes 5 and "08" is not read as octal.
level=$((10#$level))

echo "Connecting to bandit${level}@${HOST} on port ${PORT} ..."
exec ssh "bandit${level}@${HOST}" -p "$PORT"
