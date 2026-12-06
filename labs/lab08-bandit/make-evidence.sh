#!/usr/bin/env bash
# make-evidence.sh — collects all evidence files for Lab 8 into evidence/.
#
# Run it from anywhere:  ./make-evidence.sh
# Works on macOS and on Ubuntu. Needs ShellCheck installed.
# Two steps are interactive: you type the Bandit password yourself, then `exit`.

set -euo pipefail

cd "$(dirname "$0")"
mkdir -p evidence
chmod +x scripts/bandit.sh

if ! command -v shellcheck >/dev/null 2>&1; then
    echo "ShellCheck is not installed." >&2
    echo "  macOS:  brew install shellcheck" >&2
    echo "  Ubuntu: sudo apt install shellcheck" >&2
    exit 1
fi

# 1. ShellCheck: no output means no findings, so the exit code is recorded too.
{
    echo "\$ shellcheck --version"
    shellcheck --version
    echo
    echo "\$ shellcheck scripts/bandit.sh"
    rc=0
    shellcheck scripts/bandit.sh || rc=$?
    echo "exit code: $rc"
} > evidence/shellcheck-clean.txt 2>&1
echo "[1/4] evidence/shellcheck-clean.txt"

# 2. Refusals: missing argument and several kinds of wrong argument.
run_case() {
    echo "\$ ./scripts/bandit.sh $*"
    rc=0
    ./scripts/bandit.sh ${1+"$@"} || rc=$?
    echo "exit code: $rc"
    echo
}
{
    run_case
    run_case abc
    run_case -3
    run_case 1 2
} > evidence/script-run-no-argument.txt 2>&1
echo "[2/4] evidence/script-run-no-argument.txt"

# 3–4. Real connections, recorded with `script`. macOS and Linux spell it differently.
record() {
    local level="$1" out="$2"
    echo
    echo ">>> Level $level: type the password for bandit$level, then type: exit"
    echo ">>> Do NOT cat any password file during this session — it would be recorded."
    if [[ "$(uname)" == "Darwin" ]]; then
        script -q "$out" ./scripts/bandit.sh "$level"
    else
        script -q -c "./scripts/bandit.sh $level" "$out"
    fi
}
record 5 evidence/script-run-level-5.txt
echo "[3/4] evidence/script-run-level-5.txt"
record 12 evidence/script-run-level-12.txt
echo "[4/4] evidence/script-run-level-12.txt"

echo
echo "Done. Files in evidence/:"
ls -l evidence
