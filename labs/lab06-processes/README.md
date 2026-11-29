# Lab 6 — Live processes and memory pressure

Pair: Muratuly (worked alone)
Machine: MacBook (Apple M2), VMware Fusion; guests: Ubuntu 26.04 LTS aarch64 (lab01), Windows 11 ARM64
Date: 30.11.2026 (resubmission after review)

## What I did

1. Picked one program that exists on both guests: `vmtoolsd` (VMware Tools). Recorded it in three tools: `ps`/`htop` on Ubuntu, Task Manager and Process Explorer on Windows.
2. Created a swap file on Ubuntu, then ran a Python script that allocates memory in blocks. Recorded `free -h` before, during and after. A bigger allocation made the OOM killer stop the script.
3. Looked for the kernel record of the kill with `journalctl`. On Windows, searched Event Viewer for Resource-Exhaustion-Detector, Event 2004, and caused it with a PowerShell allocation loop.

## Result: one process in three tools

| Tool | Process | PID | Parent | Memory | Handles / fds |
|---|---|---|---|---|---|
| ps (Ubuntu) | vmtoolsd | 1128 | 1 | RSS 12036 KB, VSZ 117840 KB | 9 fds (`/proc/1128/fd`) |
| htop (Ubuntu) | vmtoolsd | 1128 (+ threads 1189, 1196, 1197) | 1 (from ps) | RES 12036 KB, VIRT 115M, SHR 6428 KB | see ps |
| Task Manager (Windows) | vmtoolsd.exe | 3448 | not shown | 2,164 K (active private working set) | 355 |
| Process Explorer (Windows) | vmtoolsd.exe | 3448 | services.exe (832) | Private Bytes 9,556 K, Working Set 22,512 K | 354 |

## Where the tools disagree

- **Windows memory:** the same process 3448 shows 2,164 K in Task Manager and 22,512 K in Process Explorer. Тask Manager shows "active private working set": only the private memory the process is actively using right now. Process Explorer shows two other numbers: Private Bytes (all memory committed only for this process) and Working Set (all its pages currently in RAM, including shared ones, like DLLs). These are three different counters, so the same process gets three different values.
- **Another example:** `explorer.exe` (PID 11176): Private Bytes 193,748 K, Working Set 431,428 K, a gap of about 237 MB. Working Set is bigger than Private Bytes because it also counts shared pages (DLLs and system libraries) that many processes use at once. Private Bytes counts only what belongs to this process alone.
- **Linux:** `ps` shows one row, `htop` shows four rows (PIDs 1128, 1189, 1196, 1197) with the same RES and VIRT. htop shows threads as separate rows. They have their own PIDs (1189, 1196, 1197), but they are inside the same process 1128, so RES and VIRT are the same for all of them.
- **Handles:** 355 in Task Manager and 354 in Process Explorer. The two tools were read a few minutes apart, and the number of open handles changes while the program works.
- **Second process:** Windows has two `vmtoolsd.exe`: PID 3448 (SYSTEM, parent services.exe 832) and PID 9340 (user session). They are different processes.
- **Parent column:** Task Manager does not show the parent, Process Explorer does (Properties → Image → Parent: services.exe (832)).

## Memory pressure (Ubuntu)

Swap file created (`fallocate`, `chmod 600`, `mkswap`, `swapon`), 1 GB.

| Moment | used | free | available | swap used |
|---|---|---|---|---|
| before-run | 320Mi | 1,2Gi | 1,3Gi | 16Mi |
| during-run | 1,5Gi | 57Mi | 56Mi | 487Mi |
| after-run | 304Mi | 1,3Gi | 1,3Gi | 29Mi |

When the script allocated memory, free memory dropped to about 57 MB and the system started moving data to swap (487 Mi used). After the script finished, memory went back to normal and swap use dropped to 29 Mi.

`vmstat 1` during the first run is saved in `evidence/vmstat-during.txt`.

## Kernel log and Event Viewer

**Linux OOM record** (`evidence/oom-kernel-log.txt`, from `journalctl -k` of the previous boot):

`Out of memory: Killed process 106118 (python3) total-vm:2391608kB, anon-rss:1354208kB ... UID:1000 oom_score_adj:0`

**Windows Event Viewer:** first search in System log for Event 2004 found only one event from source `Setup` (3 Nov), not the one I needed (`event-viewer-2004-before.png`). Then I ran in PowerShell `$x=@(); while($true){$x+=,(New-Object byte[] 100MB)}` until `System.OutOfMemoryException` (`powershell-memory-failure.png`). After that the System log had: Warning, 11/30/2026 12:16:40 AM, source Resource-Exhaustion-Detector, Event ID 2004, "Windows successfully diagnosed a low virtual memory condition". Largest consumers: `powershell.exe` (7220) 9849614336 bytes, `MsMpEng.exe` (3596) 312885248 bytes, `explorer.exe` (6432) 133902336 bytes.


## What did not work the first time

- Memory pressure step was not done at all in the first submission (no swap, no allocation, no before/during/after).
- In my first OOM run the "during" measurement was taken after the process was already killed, so it showed no pressure. I repeated the run and recorded a clean series.
- I typed `head -n 06` instead of `head -n -6` and truncated `memory-pressure.txt`, so the early blocks were lost. I recorded a new clean series (before-run / during-run / after-run).
- The old kernel log extract was unrelated (audio, network), replaced by `oom-kernel-log.txt`.
- The old Event Viewer screenshot showed an unrelated TPM-WMI event, replaced.
- `task-manager.png` link was broken and the old table had memory in the Parent column. Fixed.
- Digits stopped typing in the Ubuntu console several times, I restarted the VM and re-enabled swap (`sudo swapon /swapfile`).
- The shared folder was not mounted after reboot, fixed with `sudo vmhgfs-fuse .host:/ /mnt/hgfs -o allow_other`.

## Evidence

Text:
- [memory-pressure.txt](evidence/memory-pressure.txt)
- [vmstat-during.txt](evidence/vmstat-during.txt)
- [oom-kernel-log.txt](evidence/oom-kernel-log.txt)
- [vmtoolsd-linux.txt](evidence/vmtoolsd-linux.txt)

Screenshots:
- [htop-vmtoolsd.png](evidence/htop-vmtoolsd.png)
- [htop.png](evidence/htop.png)
- [task-manager-vmtoolsd.png](evidence/task-manager-vmtoolsd.png)
- [process-explorer-vmtoolsd.png](evidence/process-explorer-vmtoolsd.png)
- [process-explorer-vmtoolsd-properties.png](evidence/process-explorer-vmtoolsd-properties.png)
- [process-explorer.png](evidence/process-explorer.png)
- [event-viewer-2004-before.png](evidence/event-viewer-2004-before.png)
- [event-viewer-2004-list.png](evidence/event-viewer-2004-list.png)
- [event-viewer-2004.png](evidence/event-viewer-2004.png)
- [powershell-memory-failure.png](evidence/powershell-memory-failure.png)
