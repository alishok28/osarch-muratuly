# Lab 8 — Bandit 0–12, and your first bash script

Solo: Muratuly 
Machine: MacBook Air (macOS Terminal) → SSH to bandit.labs.overthewire.org:2220
Date: 06.12.2026

> No passwords are published in this report or anywhere in this repository.

## What I did

Every level starts the same way:

```bash
ssh banditN@bandit.labs.overthewire.org -p 2220
```

`N` is the level number, and the password is the one found on the previous level.

### Levels 0–12: command + reasoning

| Level | Command that found the password | Why it works |
|---|---|---|
| 0 → 1 | `cat readme` | The password was in a plain text file in the home directory, and `cat` prints a file's contents. |
| 1 → 2 | `cat ./-` | For `cat`, a lone `-` means "read standard input", so I gave a path (`./` = current directory) to make it clear that `-` is a file. |
| 2 → 3 | `cat -- "--spaces in this filename--"` | Quotes make the name with spaces one argument, and `--` tells `cat` that options are over, so a name that starts with `--` is not read as an option. |
| 3 → 4 | `ls --all` → `cat ...Hiding-From-You` | A name that starts with a dot is hidden, so plain `ls` showed nothing; `--all` (same as `-a`) shows hidden files. |
| 4 → 5 | `file ./*` → `cat ./-file07` | `file` detects the type from the content. Only one of the ten files was `ASCII text`, and the rest were `data`. |
| 5 → 6 | `find . -size 1033c` → `cat ./maybehere07/.file2` | There are 20 directories with many files, so I searched by property, not by name. The `c` suffix means bytes (without it `find` counts 512-byte blocks), and only one file had exactly 1033 bytes. |
| 6 → 7 | `find / -user bandit7 -group bandit6 -size 33c 2>/dev/null` | The file could be anywhere, so I searched from the root `/` with all three properties. `2>/dev/null` throws away hundreds of "Permission denied" errors (stderr, stream 2). |
| 7 → 8 | `grep millionth data.txt` | The file has tens of thousands of lines, and `grep` prints only the line that contains the word. |
| 8 → 9 | `sort data.txt \| uniq -u` | `uniq` only compares neighbouring lines, so `sort` first puts equal lines next to each other, and `uniq -u` keeps the one line that has no duplicate. |
| 9 → 10 | `strings data.txt \| grep ==` | `file` said the file is `data` (binary). `strings` pulls out the readable text, and `grep` keeps the lines with `==`. |
| 10 → 11 | `base64 -d data.txt` | The file was base64-encoded text, and `-d` decodes it. |
| 11 → 12 | `cat data.txt \| tr 'A-Za-z' 'N-ZA-Mn-za-m'` | The letters were rotated by 13 (ROT13). `tr` maps the two sets position by position: A→N … M→Z, N→A … Z→M, and the same for lower case. |
| 12 → 13 | `xxd -r`, then a loop of `file` → `mv` → `gzip -d` / `bzip2 -d` / `tar -xf` | The file was a hexdump of a file compressed many times. `xxd -r` turned it back into bytes, and `file` named the next layer every time, so I never had to guess the order. Details are below. |

#### Level 12 → 13 step by step

The home directory is read-only, so I worked in a temporary directory:

```bash
mktemp -d                      # /tmp/tmp.XXXXXXXXXX
cd /tmp/tmp.XXXXXXXXXX
cp ~/data.txt .
xxd -r data.txt > data         # hexdump -> binary
```

Then I repeated one loop: `file data`, and act on the answer.

| `file` said | What I did |
|---|---|
| `gzip compressed data` | `mv data data.gz && gzip -d data.gz` |
| `bzip2 compressed data` | `mv data data.bz2 && bzip2 -d data.bz2` |
| `POSIX tar archive` | `tar -xf data`, `ls` to see the new name (`data5.bin`, `data6.bin`, `data8.bin`), `mv dataN.bin data` |
| `ASCII text` | `cat data` → password for bandit13 |

The layers in my file were: hexdump → gzip → bzip2 → gzip → tar → tar → bzip2 → tar → gzip → text.

### The script

The command I typed most often was the SSH connection, so I wrote `scripts/bandit.sh`:

```bash
chmod +x scripts/bandit.sh
./scripts/bandit.sh 5          # connects as bandit5
./scripts/bandit.sh 12         # connects as bandit12
./scripts/bandit.sh            # refuses: no argument
./scripts/bandit.sh abc        # refuses: not a number
```

What it does:

- `set -euo pipefail`: stop on any error, on unset variables, and on failures inside pipes.
- It refuses with a message on stderr and exit code 1 when the number of arguments is not exactly one.
- It refuses when the argument is not digits only (`[[ $level =~ ^[0-9]+$ ]]`). This also rejects `-3`, `5a` and an empty string.
- `$((10#$level))` turns `05` into `5`, so the user name is `bandit5`, not `bandit05`.
- It never stores the password: SSH asks for it at its own prompt.
- `exec ssh ...` replaces the script process with SSH, so no extra shell stays behind.

## Result

- Levels 0–12 are solved, and I logged in as `bandit13`.
- `scripts/bandit.sh` is executable, takes the level as an argument, refuses a missing or non-numeric argument, and passes ShellCheck with no findings.

## What did not work the first time

1. **I destroyed my own progress with `mv` (level 12).** After a `tar` step I ran `mv data.txt data`, thinking `data.txt` was the new file. That overwrote the tar archive I was working on with the original hexdump. `file data` then said `ASCII text`, which looked like the finish, but `head -3 data` showed hex numbers, not a password. `mv` overwrites the target without asking. I copied `data.txt` again and redid the layers, this time running `ls` before every `mv` and renaming only the new `dataN.bin` file. `mv -i` would have asked before overwriting.

2. **I put the ciphertext into `tr` (level 11).** My first try was `tr 'A-Za-z' 'Gur cnffjbeq vf ...'`, using the encrypted text itself as the second set. The output was more garbage. `tr` maps characters by position, so the second set has to be the rotated alphabet (`N-ZA-Mn-za-m`), not the data. The data comes in through the pipe.

3. **I read the output of `file` as a file name (level 9).** `file data.txt` printed `data.txt: data`, and I then ran `cat data` and `sort data` and got "No such file or directory". The format is `name: type`, so `data` was the type (binary), and the name was still `data.txt`.

4. **I copied help notation literally (levels 3 and 5).** From `man ls` I typed `ls [-a|--all]`, and bash ran `ls [-a` and tried to run `--all]` as a command, because `|` is a pipe in bash. Later `find . -size 1033<n>` gave `syntax error near unexpected token 'newline'`, because `<` and `>` are redirections. In man pages, `[...]` means "optional", `|` means "or", and `<...>` means "put your value here".

5. **`cat "--spaces in this filename--"` was read as an option (level 2).** The quotes were right, but the name starts with `--`. My next try, `cat "-- --spaces in this filename--"`, put `--` inside the quotes, which made it part of the name. `--` has to be a separate argument outside the quotes.

## Evidence

- [scripts/bandit.sh](scripts/bandit.sh) — the script
- [evidence/script-run-level-5.txt](evidence/script-run-level-5.txt) — the script connects to level 5
- [evidence/script-run-level-12.txt](evidence/script-run-level-12.txt) — the same script connects to a second level, 12
- [evidence/script-run-no-argument.txt](evidence/script-run-no-argument.txt) — refusal with no argument, `abc`, `-3` and two arguments, each with exit code 1
- [evidence/shellcheck-clean.txt](evidence/shellcheck-clean.txt) — `shellcheck scripts/bandit.sh` with no findings and exit code 0
- [make-evidence.sh](make-evidence.sh) — the commands that produced the evidence files above

## Appendix A — `scripts/bandit.sh`

```bash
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
```

## Appendix B — how the script behaves

```text
$ ./scripts/bandit.sh
Error: expected exactly one argument (the level number), got 0.
Usage: bandit.sh <level>
  <level>  Bandit level number, for example 0, 5 or 12
exit code: 1

$ ./scripts/bandit.sh abc
Error: 'abc' is not a level number. Use digits only, for example: 5
Usage: bandit.sh <level>
  <level>  Bandit level number, for example 0, 5 or 12
exit code: 1

$ ./scripts/bandit.sh 5
Connecting to bandit5@bandit.labs.overthewire.org on port 2220 ...
bandit5@bandit.labs.overthewire.org's password:
```

The full, real output is in the `evidence/` files.
