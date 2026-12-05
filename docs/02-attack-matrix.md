# 02 — Attack matrix

Every service in the lab, mapped across technique, defect class, evidence strength,
and written report. This is the index that ties the two repositories together.

## The matrix

| # | Service | Port | CVE | ATT&CK | Defect class | Evidence | Report |
|---|---------|------|-----|--------|--------------|----------|--------|
| 1 | vsftpd 2.3.4 | 21 | [CVE-2011-2523](https://nvd.nist.gov/vuln/detail/CVE-2011-2523) | T1190 | Trojaned artifact | **Shell captured, root** | [03](https://ovo-coder.github.io/pentest-reports/reports/03-vsftpd-backdoor.html) |
| 2 | UnrealIRCd 3.2.8.1 | 6667 | — | T1190 | Trojaned artifact | **Shell captured, `ircd`** | [04](https://ovo-coder.github.io/pentest-reports/reports/04-unrealircd-backdoor.html) |
| 3 | distccd | 3632 | — | T1210 | Insecure by design | Service identified only | [05](https://ovo-coder.github.io/pentest-reports/reports/05-distccd-exposure.html) |
| 4 | Samba 3.0.24 | 139, 445 | [CVE-2007-2447](https://nvd.nist.gov/vuln/detail/CVE-2007-2447) | T1210 | Ordinary vulnerability | Shell captured, root | [02](https://ovo-coder.github.io/pentest-reports/reports/02-enumeration.html) |
| 5 | OpenSSH 4.7p1 | 22 | — | T1078.001 | Misconfiguration | Shell → root via sudo | [01](https://ovo-coder.github.io/pentest-reports/reports/01-ssh-exploitation.html) |

The **Evidence** column is the honest one. Row 3 has no shell in it, and that is
recorded rather than smoothed over.

## Three defect classes, three different fixes

The reason this matrix groups by defect class rather than by severity is that the
class determines the remediation, and getting that wrong is a real failure mode.

| Class | Services | Correct response | Wrong response |
|---|---|---|---|
| **Trojaned artifact** | vsftpd, UnrealIRCd | Distrust the artifact. Rebuild from verified source. Pin hashes. | "Upgrade to the latest version" |
| **Ordinary vulnerability** | Samba | Patch. Normal vulnerability management. | Rebuilding from source |
| **Misconfiguration** | SSH | Change the setting; add build-time scanning | Patching (there is nothing to patch) |
| **Insecure by design** | distccd | Remove it, or segment it. Architecture, not version. | Waiting for a patch that will not come |

Four classes, and only one of them is fixed by upgrading. An assessor who files all
five as "patch management" will file three of them again next quarter.

## Chain view

Individual findings understate risk because they ignore chaining. Ordered by what
an actual intruder would do:

```
T1046  port scan          23 services, all from 2008 or earlier
  │
  ├── T1190  vsftpd        → root, unauthenticated      ← shortest path
  ├── T1190  UnrealIRCd    → ircd, unauthenticated
  ├── T1210  Samba         → root, unauthenticated
  ├── T1210  distccd       → (not tested)
  └── T1078.001 SSH        → msfadmin → root via T1548.003
```

Three independent unauthenticated paths to root on one host. That redundancy is the
headline of the enumeration report, and it is invisible in a findings list sorted by
CVSS — five cards, each rated on its own, never showing that any one of three would
have sufficed.

## Privilege obtained, by service

| Service | Shell as | Escalation needed? |
|---|---|---|
| vsftpd | `root` | None |
| Samba | `root` | None |
| SSH | `msfadmin` | Yes — `sudo` misconfiguration made it trivial |
| UnrealIRCd | `ircd` | Yes — not performed |
| distccd | — | Not tested |

Two of the five *begin* at root. This is the single most useful fact in the matrix:
the daemon's privilege level, not the vulnerability's CVSS, decides how bad a
compromise becomes.

## Coverage against MITRE ATT&CK

| Tactic | Technique covered | Not covered |
|---|---|---|
| Reconnaissance | T1595, T1592.002 (active scan, software discovery) | — |
| Initial Access | T1190, T1210, T1078.001 | Phishing, valid cloud accounts, supply-chain (as a vector, not a defect) |
| Execution | Via exploited services | — |
| Persistence | — | **Nothing.** No persistence was installed. |
| Privilege Escalation | T1548.003 | Kernel exploits, container escape |
| Defense Evasion | — | **Nothing.** No evasion tested. |
| Credential Access | `/etc/shadow` readability demonstrated | Cracking, dumping, Kerberos |
| Discovery | T1046, T1592.002 | — |
| Lateral Movement | — | **Nothing.** Single target only. |
| Collection / C2 / Exfiltration / Impact | — | Out of scope |

The empty rows are the point of this table. A matrix that only shows what was
covered flatters the tester; the gaps tell a reader where the assessment's edges
are, which is what they actually need to know.
