# cyberlab

A reproducible penetration-testing lab, built so that the environment is verified
safe **before** anything is attacked — and so every result can be traced back to
a logged execution.

The companion repository, [`pentest-reports`](https://github.com/ovo-coder/pentest-reports),
contains the written findings. This one contains the lab those findings came from.

---

## Why this repository exists

Most attack-lab repos are a folder of screenshots and a list of Metasploit commands.
This one is built around a different question: **how do you prove the lab was safe?**

Two scripts do that work:

| Script | What it enforces |
|---|---|
| [`scripts/verify_isolation.sh`](scripts/verify_isolation.sh) | Refuses to return success unless the host has no default route, no internet egress, and an interface on the lab subnet. Fails closed — anything it cannot verify counts as a failure. |
| [`scripts/run_exploit.sh`](scripts/run_exploit.sh) | Will not run unless isolation is confirmed. Only targets RFC 1918 addresses. One exploit per invocation. Logs every run. |

Neither script has an override flag. That is deliberate. An isolation check you can
skip with `--force` is not an isolation check, it is a suggestion.

---

## Ethical scope

**Every target in this repository is a virtual machine I built locally, on a
host-only network with no route to the internet.** Metasploitable 2 is published
by Rapid7 specifically as a practice target; its services and default credentials
are public knowledge.

This is not a guide to attacking systems. `run_exploit.sh` refuses public
addresses at the first gate, before it does anything else. Testing systems
without authorisation is a criminal offence in most jurisdictions, including
under the Computer Fraud and Abuse Act (US) and the Cybersecurity Law (China).

---

## Architecture

```
        ┌──────────────────────────── VMnet10 (host-only) ────────────────────────────┐
        │                                                                            │
        │   ┌──────────────────────┐              ┌──────────────────────────────┐   │
        │   │  Kali Linux          │              │  Metasploitable 2            │   │
        │   │  192.168.253.129     │─── exploits ─│  192.168.253.128             │   │
        │   │                      │              │                              │   │
        │   │  nmap  msfconsole    │              │  21   vsftpd 2.3.4           │   │
        │   │                      │              │  22   OpenSSH (default creds)│   │
        │   │                      │              │  139  Samba 3.0.24           │   │
        │   │                      │              │  3632 distccd                │   │
        │   │                      │              │  6667 UnrealIRCd 3.2.8.1     │   │
        │   └──────────────────────┘              └──────────────────────────────┘   │
        │                                                                            │
        └────────────────────────────────────────────────────────────────────────────┘
                     ↑ no default route · no NAT · no internet egress
```

Both VMs are statically addressed and the network has no uplink. The absence of
a default route is the control, not a side effect — `verify_isolation.sh` checks
for it explicitly.

---

## Quickstart

```bash
git clone https://github.com/ovo-coder/cyberlab.git
cd cyberlab

# 1. Prepare the isolated network (prints the VMware GUI steps)
./scripts/lab_setup.sh

# 2. Confirm isolation — must print "Isolation confirmed"
./scripts/verify_isolation.sh

# 3. See what an exploit run would do, without doing it
./scripts/run_exploit.sh --target 192.168.253.128 --exploit vsftpd --dry-run

# 4. Run it for real (prompts for the target address as confirmation)
./scripts/run_exploit.sh --target 192.168.253.128 --exploit vsftpd

# 5. Revert the VM snapshot before the next run
```

If step 2 does not print `Isolation confirmed`, **stop**. Step 4 will refuse to
run anyway.

---

## The five services

Each has a walkthrough in [`exploits/`](exploits/) following a fixed schema, and a
written report in the companion repository.

| # | Service | Port | Technique | ATT&CK | Result | Report |
|---|---------|------|-----------|--------|--------|--------|
| 1 | vsftpd 2.3.4 backdoor | 21/tcp | Tampered upstream tarball (CVE-2011-2523) | [T1190](https://attack.mitre.org/techniques/T1190/) | Root shell, unauthenticated | [03](https://ovo-coder.github.io/pentest-reports/reports/03-vsftpd-backdoor.html) |
| 2 | UnrealIRCd 3.2.8.1 backdoor | 6667/tcp | Tampered upstream tarball | [T1190](https://attack.mitre.org/techniques/T1190/) | Shell as `ircd` (not root) | [04](https://ovo-coder.github.io/pentest-reports/reports/04-unrealircd-backdoor.html) |
| 3 | distccd | 3632/tcp | Unauthenticated remote compiler | [T1210](https://attack.mitre.org/techniques/T1210/) | **Identified only — not exploited** | [05](https://ovo-coder.github.io/pentest-reports/reports/05-distccd-exposure.html) |
| 4 | Samba usermap_script | 139/tcp | Command injection via username map script (CVE-2007-2447) | [T1210](https://attack.mitre.org/techniques/T1210/) | Covered in enumeration report | [02](https://ovo-coder.github.io/pentest-reports/reports/02-enumeration.html) |
| 5 | SSH default credentials | 22/tcp | Known default account | [T1078.001](https://attack.mitre.org/techniques/T1078/001/) | Shell → root via sudo | [01](https://ovo-coder.github.io/pentest-reports/reports/01-ssh-exploitation.html) |

Note row 3. distccd is documented as **identification, not exploitation**, because
the evidence collected supports only that. The report and this table say so rather
than implying a shell that was never captured. The full reasoning is in
[`exploits/03-distccd-3632.md`](exploits/03-distccd-3632.md).

---

## Repository layout

```
cyberlab/
├── README.md                       this file
├── docs/
│   ├── 00-lab-setup.md             VMnet, addressing, isolation rationale
│   ├── 01-methodology.md           PTES, scope, rules of engagement
│   └── 02-attack-matrix.md         technique → service → CVE → report
├── exploits/
│   ├── 01-vsftpd-2.3.4.md
│   ├── 02-unrealircd-3.2.8.1.md
│   ├── 03-distccd-3632.md
│   ├── 04-samba-usermap.md
│   └── 05-ssh-default-creds.md
├── scripts/
│   ├── verify_isolation.sh         fails closed; no override
│   ├── run_exploit.sh              gated on the above; one exploit per run
│   └── lab_setup.sh                prepares and verifies the network
└── evidence/
    └── logs/                       execution records (gitignored)
```

`evidence/logs/` is gitignored because real run logs contain host state. The
redacted excerpts that appear in the reports were copied from these logs by hand.

---

## What the scripts actually check

`verify_isolation.sh` runs four groups of checks and exits non-zero if any fail:

| # | Check | Why it matters |
|---|---|---|
| 0 | `ip` and `ping` present | Cannot verify without them — absence is a failure, not a skip |
| 1 | No default route | A default gateway is a path off the network |
| 2 | An interface inside `LAB_SUBNET` | Confirms you are actually on the lab segment |
| 3 | No HTTPS egress, no ping to `8.8.8.8` | Two independent probes; either succeeding means you are online |
| 4 | Target is RFC 1918 | Refuses to accept a public address as a target |

Check 4 is the one that matters most. It is the difference between a lab tool and
something that could be pointed at a stranger's server by a typo.

---

## Reproducing a specific report

Each report in `pentest-reports` names its report ID (`LAB-2025-06` and so on).
The matching walkthrough here has the same number, so:

```
report LAB-2025-06  →  exploits/01-vsftpd-2.3.4.md  →  ./scripts/run_exploit.sh --exploit vsftpd
```

The log written to `evidence/logs/` at run time is the raw material the report's
evidence section was built from.

---

## Limitations, stated plainly

- **Metasploitable 2 dates from 2009.** Its kernel is 2.6.24. Nothing here
  demonstrates current exploit development; it demonstrates methodology on a
  target designed to be broken.
- **distccd was not exploited.** See row 3 above.
- **The Samba service has no standalone walkthrough.** It is covered inside the
  enumeration report, and a separate file would duplicate that evidence rather
  than add to it.
- **No Windows, AD, or cloud targets.** The lab is Linux services only.
- **Metasploit is doing much of the work.** The purpose is to show the workflow
  and the reasoning around it, not to write exploits from scratch.

---

## Author

Lennox Nyemba — Computer Science undergraduate, China University of Petroleum
(Beijing), 2027. Interests: network and computing systems security.

Licensed MIT. See [LICENSE](LICENSE).
