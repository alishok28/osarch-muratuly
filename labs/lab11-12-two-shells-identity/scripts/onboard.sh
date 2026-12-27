#!/usr/bin/env bash
# Onboard a new employee: account, group, home, shared folder, password policy.
# Usage: sudo ./onboard.sh <username> "<Full Name>"
set -Eeuo pipefail

readonly GROUP="lab-staff"
readonly SHARED="/srv/lab-staff"
readonly MAX_DAYS=42
readonly WARN_DAYS=7
readonly MIN_LENGTH=12
created=0

fail() {
    echo "Error: $1" >&2
    exit 1
}

on_error() {
    local line=$1
    trap - ERR
    echo "Error: onboarding failed at line $line." >&2
    if (( created )); then
        userdel -r "$username" 2>/dev/null || true
        echo "The incomplete account '$username' was removed. Fix the problem and run again." >&2
    fi
    exit 1
}
trap 'on_error "$LINENO"' ERR

# 1. Validate everything before changing anything
(( $# == 2 )) || fail "expected 2 arguments. Usage: sudo $0 <username> \"<Full Name>\""
username=$1
full_name=$2

[[ "$username" =~ ^[a-z][a-z0-9-]{1,19}$ ]] ||
    fail "username '$username' is invalid. Use 2-20 characters: lower-case letters, digits, hyphens; start with a letter."
[[ -n "$full_name" && "$full_name" != *[:,]* ]] ||
    fail "full name must not be empty or contain ':' or ','."
(( EUID == 0 )) || fail "administrator rights are required. Run with sudo."

if getent passwd "$username" >/dev/null; then
    fail "user '$username' already exists (uid $(id -u "$username")). Nothing was changed. Choose another username or remove the old account first."
fi
if getent group "$username" >/dev/null; then
    fail "a group named '$username' already exists. Nothing was changed. Choose another username."
fi
[[ ! -e "/home/$username" ]] ||
    fail "/home/$username already exists without an account. Nothing was changed. Check whose files these are first."

read -r -s -p "Temporary password (at least $MIN_LENGTH characters): " password || fail "no password was entered. Nothing was changed."
echo
read -r -s -p "Repeat the password: " repeated || fail "the password was not repeated. Nothing was changed."
echo
[[ "$password" == "$repeated" ]] || fail "the passwords do not match. Nothing was changed."
(( ${#password} >= MIN_LENGTH )) || fail "the password is shorter than $MIN_LENGTH characters. Nothing was changed."

# 2. Department group and its shared folder (kept if they already exist)
if ! getent group "$GROUP" >/dev/null; then
    groupadd "$GROUP"
fi
mkdir -p "$SHARED"
chown "root:$GROUP" "$SHARED"
chmod 2770 "$SHARED"

# 3. Account with a private home
created=1
useradd --create-home --shell /bin/bash --comment "$full_name" --groups "$GROUP" "$username"
chmod 700 "/home/$username"
printf '%s:%s\n' "$username" "$password" | chpasswd
unset password repeated

# 4. Password policy: expires after 42 days, must be changed at first login
chage --maxdays "$MAX_DAYS" --warndays "$WARN_DAYS" --lastday 0 "$username"

echo "User '$username' ($full_name) was created."
echo "Groups: $(id -nG "$username")"
echo "Home: /home/$username (700). Shared folder: $SHARED (2770)."
echo "The password must be changed at first login and expires after $MAX_DAYS days."
