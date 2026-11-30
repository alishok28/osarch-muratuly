# Lab 7 — CLI dojo

Student: Muratuly (worked alone)
Machine: Windows 11 ARM64 guest in VMware Fusion on MacBook (Apple M2)
Shell: cmd.exe (UAC prompt was used only for #18)
Time: stopwatch reading at the moment each challenge was solved.

| # | Challenge | Command | Time |
|---|---|---|---|
| 1 | Print the full path of the current directory | `cd` | [0:01] |
| 2 | Show computer name and user | `whoami` | [0:03] |
| 3 | Create C:\dojo\logs\old and C:\dojo\backup in one command | `mkdir C:\dojo\logs\old C:\dojo\backup` | [0:07] |
| 4 | notes.txt with "dojo started" and current time | `(echo dojo started& echo %time%) > C:\dojo\notes.txt` | [0:12] |
| 5 | Full path of ping | `where ping` | [0:15] |
| 6 | IPv4, gateway, DNS only | `ipconfig /all \| findstr /i /c:"IPv4" /c:"Default Gateway" /c:"DNS Servers"` | [0:27] |
| 7 | Save processes to procs.txt, print line count | `tasklist > C:\dojo\procs.txt` then `find /c /v "" C:\dojo\procs.txt` | [0:35] |
| 8 | Start Notepad, find PID, end it by PID | `start notepad`, `tasklist \| findstr /i notepad`, `taskkill /pid <PID> /f` | [0:45] |
| 9 | Only ERROR lines of app.log | `findstr ERROR C:\dojo\logs\app.log` | [0:51] |
| 10 | Count of non-INFO lines | `findstr /v INFO C:\dojo\logs\app.log \| find /c /v ""` | [0:55] |
| 11 | Copy app.log to backup, show both sizes | `copy C:\dojo\logs\app.log C:\dojo\backup\` then `dir C:\dojo\logs\app.log C:\dojo\backup\app.log` | [1:02] |
| 12 | dir of missing folder: nothing on screen, error in errors.txt | `dir C:\nothing-here > nul 2> C:\dojo\errors.txt` | [1:10] |
| 13 | Ping gateway once, print gateway OK or DOWN | `ping -n 1 172.16.255.2 >nul && echo gateway OK \|\| echo gateway DOWN` | [1:18] |
| 14 | Lines mentioning user1, case-insensitive, with line numbers | `findstr /i /n user1 C:\dojo\logs\app.log` | [1:27] |
| 15 | scores.txt sorted high to low | `sort /r C:\dojo\scores.txt` | [1:37] |
| 16 | Processes using more than 50 MB | `tasklist /fi "memusage gt 51200"` | [1:45] |
| 17 | Process listening on TCP 135 | `netstat -ano \| findstr ":135 " \| findstr LISTENING`, then `tasklist /fi "pid eq 704"` | [1:59] |
| 18 | dojo.test to 127.0.0.1, prove, undo, prove | see below | [2:13] |
| 19 | All files under C:\dojo with path and size | `for /r C:\dojo %f in (*) do @echo %f %~zf` | [2:20] |
| 20 | robocopy mirror with log, add, delete, repeat | see below | [2:36] |

## Notes on specific challenges

**#14:** `user1` is matched as a substring, so it also matches user10 to user19, plus the ERROR and WARN lines for user1. That is why there are more than one line (13 lines).

**#17:** TCP 135 is listened to by `svchost.exe` (PID 704), the RPC endpoint mapper service.

**#18:** (elevated prompt) `echo 127.0.0.1 dojo.test >> %SystemRoot%\System32\drivers\etc\hosts`, `ping -n 1 dojo.test` (reply from 127.0.0.1), then `findstr /v "dojo.test" ...hosts > %TEMP%\hosts.new` and `copy /y %TEMP%\hosts.new ...hosts`, `ipconfig /flushdns`, `ping -n 1 dojo.test` (could not find host).

**#20:** I read `robocopy /?` for /MIR, /LOG and the exit codes. Command: `robocopy C:\dojo\logs C:\dojo\backup\logs /MIR /LOG+:C:\dojo\robocopy.log`, exit code checked with `echo %errorlevel%` on a separate line.
- Run 1: exit 1, files were copied.
- Run 2 (after adding new.txt): exit 1, one new file copied.
- Run 3 (after deleting new.txt): exit 2, an extra file in the destination was found and purged by /MIR, nothing copied.
- Run 4: exit 0, source and destination are identical.

## What did not work the first time

- My first attempts to append to the evidence file with `>>` had syntax errors, so I built `output-all-challenges.txt` with one script at the end.
- `timeout /nobreak` swallowed the rest of the pasted lines, so I replaced it with `ping -n 4 127.0.0.1 >nul`.

## Evidence

- [output-all-challenges.txt](evidence/output-all-challenges.txt)
- Screenshots: [ch01.png](evidence/screenshots/ch01.png) ... [ch20.png](evidence/screenshots/ch20.png)
