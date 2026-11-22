# Lab 6 — Live processes and memory pressure

Pair: Muratuly (worked alone)
Machine: MacBook (Apple M2), VMware Fusion; guests: Ubuntu 26.04 LTS aarch64 (lab01), Windows 11 ARM64
Date: 22.11.2026

## What I did

### 1. One process in three tools
Windows: `explorer.exe`, PID 11176. Ubuntu: `systemd-journald`, PID 647 (earlier 645, the process restarted).

Process explorer was used

### 2. Memory pressure (Ubuntu)


### 3. Kernel log and Event Viewer


## Result

| Tool | Process | PID | Parent | Memory |
|---|---|---|---|---|
| Task Manager | explorer.exe | 11176 | Memory 28 316 K |
| Process Explorer | explorer.exe | 11176 | Working Set 431 428 K, Private Bytes 193 748 K |
| htop | systemd-journald | 647 | 1 | RES 24472 K, VIRT 58848 K |
| ps | systemd-journald | 647 | 1 | RSS 24468 K, VSZ 58848 K |


## What did not work the first time

1. Language changed and I couldn't type in numbers so I restarted virtual machine
2. `ps ... vsz, cmd` with space gave me`unsupported option (BSD syntax)`.

## Evidence
- [evidence/memory-pressure.txt](evidence/memory-pressure.txt) — free -h и ps for systemd-journald
- [evidence/kernel-log-extract.txt](evidence/kernel-log-extract.txt) — core journal 
- [evidence/task-manager.png](evidence/task-manager.png) — explorer.exe in Task Manager
- [evidence/process-explorer.png](evidence/process-explorer.png) — explorer.exe in Process Explorer
- [evidence/htop.png](evidence/htop.png) — systemd-journald in htop
- [evidence/event-viewer.png](evidence/event-viewer.png) — journal System