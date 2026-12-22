# Ticket 3 — The intern cannot see the shared folder

## 1. What was asked

> From: Madina S. (Accounts)
> Subject: internet not working on the new machines
>
> The intern cannot open the shared folder and says the internet is
> broken. I checked on my machine and everything is fine. Both new
> computers have the problem. It was working on Friday. Please fix
> today, we have reporting.

## 2. What was actually needed

**Where the request is wrong or incomplete**

- **The subject line and the complaint describe two different things.** The subject says "internet not working", but the actual complaint is about a *shared folder*. A shared folder (SMB) lives on the local network and does not need the internet at all. So "the internet is broken" is the intern's guess, not a diagnosis, and the real fault could be local, external, or in name resolution. I treated "internet" as a symptom to check, not as the answer.
- **"I checked on my machine and everything is fine"** proves only that the network outside the two new machines works. Her machine can have different settings. It narrows the fault to the new machines themselves, which is useful, but it is not evidence that their configuration is correct.
- **"Both new computers have the problem"** invites the assumption of one shared cause. The two machines run different operating systems, so I did not assume the fault was the same on both — and it was not.
- **"It was working on Friday"** means something changed: a setting, an update, someone "tidying up". A fault that appears after a weekend usually lives in saved configuration, which means a fix that is not saved to configuration would come back at the next reboot.
- **"Please fix today"** pushes towards a quick fix. I did a quick fix first to unblock the user, but then found the saved setting that caused it and fixed that too, and checked after a reboot.

**What I would have asked Madina**

1. What exactly does the intern see — an error message, a spinning icon? A screenshot.
2. What is the path to the shared folder (`\\server\share`), and which computer hosts it?
3. Did anyone install updates or change settings on these machines since Friday?
4. Do the new machines get their network settings automatically, like hers?

**What I assumed instead**

- **The two machines were not issued by the instructor**, so I used my own VMs from Ticket 1: `lab01-ubuntu` (Ubuntu 26.04 ARM) and `ticket1-winw11-arm` (Windows 11 ARM), both on VMware Fusion NAT, subnet `172.16.255.0/24`, gateway and DNS `172.16.255.2`.
- **I injected one fault into each machine myself** (described in section 3). That means my diagnosis was not blind. To make it honest anyway I did not go straight to the known cause: I went bottom-up through every layer on each machine and recorded every wrong guess and mistake in the transcripts as it happened.
- **There is no file server in my lab**, so I could not open a real shared folder. I used "the two machines can reach each other and the outside" as the stand-in for "the shared folder works", and I say this openly rather than pretending a share was tested.

## 3. What I did

### 3.1 Preparation
1. Created this folder in my semester repository.
2. Took a VMware snapshot `clean-before-ticket3` of each VM (powered off) so the machines can be restored after the ticket.

### 3.2 Fault injection (done by me, before diagnosis)

**Linux — wrong DNS server, saved in a separate netplan file:**
```bash
sudo nano /etc/netplan/90-office.yaml
```
```yaml
network:
  version: 2
  ethernets:
    enp2s0:
      dhcp4: true
      dhcp4-overrides:
        use-dns: false
      dhcp6-overrides:
        use-dns: false
      nameservers:
        addresses: [172.16.255.250]
```
```bash
sudo chmod 600 /etc/netplan/90-office.yaml
sudo netplan apply
```
Getting this file accepted took three attempts (a typo `adresses`, then a networkd rule that `use-dns` must match in `dhcp4-overrides` and `dhcp6-overrides`). Both errors told me the file and line, which is the same skill I later used for diagnosis.

**Windows — wrong default gateway, static configuration:**
```cmd
netsh interface ipv4 set address name="Ethernet" static 172.16.255.163 255.255.255.0 172.16.255.1
netsh interface ipv4 set dnsservers name="Ethernet" static 172.16.255.2 primary
```

Both faults were confirmed to survive a reboot ("it was working on Friday"), then a second snapshot `fault-injected` was taken of each VM.

### 3.3 Diagnosis
Full tables: [`transcript-linux.md`](transcript-linux.md), [`transcript-windows.md`](transcript-windows.md).

Both machines showed the same symptom ("no internet") but had **different faults on different layers**:

| | Linux | Windows |
|---|---|---|
| Symptom | `Temporary failure in name resolution` — not one packet sent | Name resolved, then `Request timed out` |
| Link, address, local network | Fine (`UP`, DHCP address, gateway `.2` replies) | Fine (address `.163`, `.2` replies) |
| Outside by IP (`8.8.8.8`) | **Works** | **Fails** |
| Names (DNS) | **Fail** | **Work** |
| What was wrong | DNS server set to `172.16.255.250`, where nothing exists | Default gateway set to `172.16.255.1`, which is not a router |
| Where it was saved | Extra netplan file `/etc/netplan/90-office.yaml`, dated after the installer file | Static adapter config (`DHCP enabled: No`) + a persistent default route |

The key moment on Linux was row 6: `8.8.8.8` replied, which proved "the internet is broken" was wrong and pointed at DNS. `/etc/resolv.conf` was a dead end (it shows only the local stub `127.0.0.53`); `resolvectl status` named the real server.

The key moment on Windows was row 7: `.1` answers ping, so it *looks* like a gateway — but with TTL 64 instead of 128 like everything else, and `tracert` showed it forwards nothing. It is the Mac host's own adapter, not the NAT router.

Dead ends kept in the transcripts: typing the expected output instead of the command (twice), `resolv.conf`, a `dig` reply it could not parse, `cat` without `sudo`, and a console keyboard layout switch in the middle of the Linux run.

### 3.4 Fix

**Linux** — first a temporary fix to unblock the user, then the real one:
```bash
sudo resolvectl dns enp2s0 172.16.255.2          # temporary, lost on reboot
sudo mkdir -p /root/netplan-disabled
sudo mv /etc/netplan/90-office.yaml /root/netplan-disabled/
sudo netplan apply
sudo reboot                                      # then: ping google.com, resolvectl status
```

**Windows** — back to automatic configuration:
```cmd
netsh interface ipv4 set address name="Ethernet" source=dhcp
netsh interface ipv4 set dnsservers name="Ethernet" source=dhcp
route print -4        & rem Persistent Routes: None
```
Then a restart and `ping 8.8.8.8` again.

Both machines were checked after a reboot, and against each other.

Decision — **move the bad netplan file out instead of deleting it**: deleting would destroy the evidence of what was changed; moving it to `/root/netplan-disabled/` removes it from the configuration but keeps it for whoever asks "who did this and when".

Decision — **return Windows to DHCP instead of correcting the static gateway**: Madina's working machine gets its settings automatically. Typing the correct gateway by hand would also work today, but it would break again the day the network changes. DHCP is how every other machine in the office is configured.

### 3.5 Which shell made the search easier

bash made the search easier. Linux keeps network configuration in plain text files (`/etc/netplan/*.yaml`), so finding the cause was `ls` and `cat` — the extra file `90-office.yaml` stood out next to the installation file. `resolvectl status` named the DNS server directly. In CMD the information was all there, but spread between `ipconfig /all`, `route print` and `netsh … show config`, and `netsh` syntax is long and unforgiving. CMD had one advantage: `ipconfig /all` shows address, gateway, DNS and DHCP state on one screen, which on Linux needs three commands.

## 4. Evidence

| File | What it proves |
|---|---|
| [`evidence/00-snapshots-ubuntu.png`](evidence/00-snapshots-ubuntu.png) | Clean and faulty states of the Linux VM were saved before diagnosis |
| [`evidence/00-snapshots-windows.png`](evidence/00-snapshots-windows.png) | Same for the Windows VM |
| [`evidence/linux-session.log`](evidence/linux-session.log) | Raw, unedited `script` log of the whole Linux diagnosis — the transcript was not written afterwards |
| [`evidence/linux-after-reboot.png`](evidence/linux-after-reboot.png) | Linux fix survives a reboot |
| [`evidence/windows-01-diagnosis.png`](evidence/windows-01-diagnosis.png), [`02`](evidence/windows-02-diagnosis.png), [`03`](evidence/windows-03-diagnosis.png) | Windows diagnosis rows 1–8 as they happened |
| [`evidence/windows-04-root-cause.png`](evidence/windows-04-root-cause.png) | `netsh … show config`: DHCP off, gateway `.1` — the root cause |
| [`evidence/windows-05-fix.png`](evidence/windows-05-fix.png), [`06`](evidence/windows-06-fixed.png) | Back on DHCP, gateway `.2`, no persistent route, internet back |
| [`evidence/windows-after-reboot.png`](evidence/windows-after-reboot.png) | Windows fix survives a reboot; Windows reaches Linux |
| [`evidence/linux-ping-windows.png`](evidence/linux-ping-windows.png) | Linux reaches Windows — the two machines see each other |

## 5. What I would do differently

- **Have someone else inject the faults.** Because I broke the machines myself, I knew the answer before I started. A classmate breaking them without telling me would have given a genuinely blind diagnosis — that is the real skill this ticket tests.
- **Read `resolvectl status` before `/etc/resolv.conf`.** On Ubuntu `resolv.conf` points to the local stub `127.0.0.53`, which tells you nothing about the real DNS server.
- **Lock the console keyboard to English before starting.** A layout switch in the middle of the diagnosis cost me a reboot and a restarted recording.
- **Capture the Windows session to a file from the start**, the way `script` does on Linux. On Windows my evidence is screenshots, and part of the output scrolled off the screen before I captured it.
- **Test the actual shared folder.** I proved the machines can reach each other, not that SMB works. With a real file server I would finish with `net view \\server` and `net use`.
