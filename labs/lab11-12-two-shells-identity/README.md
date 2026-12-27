# Labs 11–12 — One tool, two shells, and onboarding, twice

Solo: Muratuly
Machine: MacBook Air (Apple M2), VMware Fusion; guests: Ubuntu 26.04 LTS aarch64 (lab01), Windows 11 ARM64 (PowerShell 5.1)
Date: 24.12.2026 (Lab 12 on Windows was rerun on 27.12.2026, see "What did not work", item 7)

Labs 11 and 12 were combined into one, so both are in this folder.

## Lab 11 — One tool, two shells

### What I did

The same menu in both shells, started without arguments:

```bash
./tool.sh
```

```powershell
.\tool.ps1
```

With an argument, the tool runs one action and exits, so the scheduler can call it: `./tool.sh disk`, `.\tool.ps1 disk`. The arguments `logs` and `users` also work.

Before handing in, I checked the bash version with `shellcheck tool.sh`.

### Result: the menu compared

| Menu entry | bash (`tool.sh`) | PowerShell (`tool.ps1`) | Easier in |
|---|---|---|---|
| 1. Disk usage | `df -h` | `Get-PSDrive` + `Select-Object` with bytes converted to GB | bash: one command, already formatted |
| 2. Ten largest files | `find -printf '%s\t%p\n' \| sort -rn \| sed -n '1,10p'` | `Get-ChildItem -Recurse \| Sort-Object Length -Descending \| Select-Object -First 10` | PowerShell: the size is a property |
| 3. Last 20 log entries | `journalctl -n 20 --no-pager` | `Get-WinEvent -LogName System -MaxEvents 20` | about the same |
| 4. Logged-on users | `w` | `quser \| Out-String` | bash: `quser` is an external program and returns text |

| | bash | PowerShell |
|---|---|---|
| Stop on errors | `set -Eeuo pipefail` | `$ErrorActionPreference = 'Stop'` |
| Report an error | `trap ... ERR` with the line number | `try` / `catch` with the message |
| Check a path | `[[ -d "$path" ]]` | `Test-Path -PathType Container` |
| Schedule | one line in `crontab` | `Register-ScheduledTask` with an action, a trigger and settings |

### Which was easier, and why

The ten largest files were easier in PowerShell. In bash, `find` gives me lines of text, so I had to print the size at the start of every line myself, only so that `sort -rn` had a number to sort by. In PowerShell every file is an object that already has a `Length`, so `Sort-Object Length` was enough, and it does not matter where the size appears on the screen. Disk usage was the other way round: `df -h` is one finished command, while `Get-PSDrive` objects needed two calculated columns to show gigabytes. For logged-on users PowerShell lost its advantage, because `quser` is an ordinary program that returns text, not objects, and its output did not even reach the transcript until I piped it through `Out-String`. Scheduling was shorter in bash (one crontab line), but Windows told me the result of the last run directly (`LastTaskResult : 0`), while for cron I had to look in the journal.

### Scheduled runs

- **Linux:** `* * * * *` in crontab ran `tool.sh disk`. The journal shows the runs at 06:42:01 and 06:43:01 UTC, and the output file has the same times.
- **Windows:** the task `Lab11-DiskReport` ran `tool.ps1 disk` every minute. `LastRunTime` is 1:36:22 PM with result 0, and the last block of output is from 13:36:22.

I removed both after collecting the evidence.

## Lab 12 — Onboarding, twice

### Target end state

| | Linux | Windows |
|---|---|---|
| Account | the username given as a parameter, here `asel-test` | the same |
| Groups | own primary group + `lab-staff` | `Users` + `LabStaff` |
| Home directory | `/home/asel-test`, mode `700` | `C:\LabHomes\asel-test`: the user, SYSTEM and Administrators only |
| Shared folder | `/srv/lab-staff`, `root:lab-staff`, mode `2770` | `C:\LabStaff`: LabStaff can modify, SYSTEM and Administrators have full control |
| Password | at least 12 characters, must be changed at first login, expires after 42 days | the same; the 42 days come from the system rule (`net accounts`) |

The 12-character minimum is checked by my scripts for the temporary password. I did not change the system-wide minimum, because that would affect every account on the machine.

### Why these groups

A new employee needs two things: to log in and to use the department's shared folder. On Windows, `Users` gives the ordinary login, and on Linux the account itself is enough. `lab-staff` / `LabStaff` gives the shared folder and nothing else. The user is not in `sudo` or `Administrators`, because nothing in the job needs administrator rights, and a mistake or a stolen password would then affect the whole machine. This is least privilege.

The `2` in mode `2770` (setgid) makes new files in the shared folder belong to `lab-staff`, so colleagues can open them.

### What I did

```bash
sudo ./onboard.sh asel-test "Asel Test"
```

```powershell
.\onboard.ps1 -UserName asel-test -FullName "Asel Test"   # in an administrator window
```

`run-linux.sh` and `run-windows.ps1` do the whole experiment: save the state before, run the onboarding, save the state after, compare the two, then run the onboarding again with the same input. `collect.sh` copies the results from the guests to this folder. The results of the Windows rerun were copied through the VMware clipboard and checked with SHA-256.

The scripts check everything before they change anything: the arguments, the username, administrator rights and whether the user exists. The password is typed in and is not stored in the scripts or in the evidence. If a step fails halfway, the incomplete account is removed.

### Result

| Check | Linux | Windows |
|---|---|---|
| Groups | `asel-test`, `lab-staff` | `Users`, `LabStaff` |
| Home is private | `drwx------` | only the user, SYSTEM and Administrators in `icacls` |
| Password must be changed | `password must be changed` in `chage -l` | `PasswordExpired` = 1 |
| A password is required | set by the script with `chpasswd` | `Password required  Yes` |
| Maximum password age | 42 days | 42 days |
| Second run | refused, exit code 1 | refused, exit code 1 |

## What did not work the first time

1. **`who` showed `1000` instead of my name.** The log had `apparmor="DENIED" profile="who" name="/etc/passwd"`: AppArmor did not let `who` read `/etc/passwd`, so it could not turn the UID into a name. It also missed my SSH session. I used `w`, which showed both sessions correctly.
2. **I pasted the new function into the middle of the old one.** An open quote in `echo "TO...` turned the next lines into text, so `read` never ran, and `set -u` stopped the script with `path: unbound variable`. I replaced the whole file. The broken version is in `tool-broken.txt`.
3. **`tool.sh` crashed on `/var/log`.** `find` could not open two directories and returned 1, and with `pipefail` and `set -e` that closed the whole menu. The trap blamed `sed`, because `$BASH_COMMAND` holds the last command of a pipeline. Now the pipeline is inside `if ! ...`, and the user gets a warning instead of a crash.
4. **The cron journal section was empty.** I had filtered with `--since "10 min ago"`, but there was a gap of almost an hour in the runs, probably because the Mac was asleep, so the entries were older. `--since today` found them.
5. **`quser` was on the screen but not in the transcript.** In PowerShell 5.1 an external program can write straight to the console, past `Start-Transcript`. `quser | Out-String` sends the output through PowerShell, and it was recorded.
6. **`onboard.ps1` refused to start.** My window did not have administrator rights. On Linux I add `sudo` to the command, but on Windows I had to open a separate window with `Start-Process powershell -Verb RunAs`.
7. **The first Windows run succeeded but did not reach the end state.** `net user asel-test` showed `Password required  No`, so Windows would have accepted an empty password, and nothing proved that the password had to be changed. I added `/passwordreq:yes`, added the `PasswordExpired` check to the captured state, removed the test account and ran everything again. Without the "after" capture I would not have noticed.

## Evidence

Lab 11:

- [scripts/tool.sh](scripts/tool.sh), [scripts/tool.ps1](scripts/tool.ps1) — the two versions of the tool
- [evidence/session-bash.txt](evidence/session-bash.txt) — all four menu entries in bash
- [evidence/session-powershell.txt](evidence/session-powershell.txt) — all four menu entries in PowerShell; entry 4 is in the second part, after the `quser` fix
- [evidence/bad-input-handling.txt](evidence/bad-input-handling.txt) — readable messages for wrong input on both systems
- [evidence/shellcheck-clean.txt](evidence/shellcheck-clean.txt) — ShellCheck has no findings for `tool.sh`
- [evidence/scheduled-run-proof.txt](evidence/scheduled-run-proof.txt) — cron and Task Scheduler both ran the tool

Lab 12:

- [scripts/onboard.sh](scripts/onboard.sh), [scripts/onboard.ps1](scripts/onboard.ps1) — the onboarding scripts
- [scripts/run-linux.sh](scripts/run-linux.sh), [scripts/run-windows.ps1](scripts/run-windows.ps1), [scripts/collect.sh](scripts/collect.sh) — how the evidence was collected
- [evidence/linux-before.txt](evidence/linux-before.txt), [evidence/linux-after.txt](evidence/linux-after.txt), [evidence/linux-diff.txt](evidence/linux-diff.txt) — users, groups, permissions and password policy on Linux
- [evidence/windows-before.txt](evidence/windows-before.txt), [evidence/windows-after.txt](evidence/windows-after.txt), [evidence/windows-diff.txt](evidence/windows-diff.txt) — the same on Windows
- [evidence/second-run-refusal.txt](evidence/second-run-refusal.txt) — the second run refuses and explains why, on both systems

Problems:

- [evidence/who-apparmor.txt](evidence/who-apparmor.txt) — `who`, `w` and the AppArmor denials
- [evidence/tool-broken.txt](evidence/tool-broken.txt) — the script with the open quote
- [evidence/find-permission-denied.txt](evidence/find-permission-denied.txt) — the crash on `/var/log`
- [evidence/windows-first-attempt.txt](evidence/windows-first-attempt.txt) — the state after the first Windows run, with `Password required  No`
