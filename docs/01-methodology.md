# 01 — Methodology

## Framework

The lab follows **PTES** (Penetration Testing Execution Standard) phases 1–5, with
**NIST SP 800-115** as the technical guide for the testing techniques themselves.

| Phase | What happens | Artefact produced |
|---|---|---|
| 1. Pre-engagement | Scope, authorisation, rules of engagement | This document |
| 2. Intelligence gathering | Host discovery, port scanning, version detection | Enumeration report |
| 3. Threat modelling | Which services are worth attacking, and why | Attack matrix |
| 4. Vulnerability analysis | Match versions to known defects | Findings list |
| 5. Exploitation | Confirm the defect is real | Execution log + shell output |
| 6. Post-exploitation | Establish impact, stop at the minimum | Evidence section |
| 7. Reporting | Write it so someone else can audit it | `pentest-reports` |

Phase 3 is the one people skip. Skipping it is why so many lab writeups are a list
of Metasploit modules in the order they were googled.

## Scope

**In scope:** every service on `192.168.253.128` that answers within the isolated
network. Full TCP range.

**Out of scope:** anything reachable from outside the lab network, the host
operating system, and any service on the attacker VM.

**Hard boundary:** no default route means no external target is reachable, whether
or not the tester intends it. The isolation is environmental, not a promise.

## Rules of engagement (lab edition)

Each of these exists to prevent a specific failure mode I have seen in lab writeups.

| Rule | Prevents |
|---|---|
| Verify isolation before every session | Accidentally scanning a real network |
| One exploit per invocation | Losing track of which step produced which result |
| Revert the snapshot between runs | A dirty target producing misleading output |
| Stop at the minimum proof of impact | Reading data or moving laterally with no evidentiary value |
| Log every run with a timestamp | Evidence that cannot be traced to an execution |
| State what was not done | A gap that the reader cannot see |

The last two are the ones that make the difference between a report that survives
questioning and one that does not.

## Severity scoring

**CVSS v3.1**, base score only. Every score in these reports carries its full vector
string and a written rationale, because the vector is what lets a reader disagree
with me on the merits rather than on vibes.

Where a score is deliberately not the maximum, the reason is written down:

- **8.8 rather than 9.8** for unrestricted sudo — requires an existing local
  foothold, so `AV:L`.
- **9.8 rather than 10.0** for UnrealIRCd — the daemon runs unprivileged, so impact
  stays in its own scope, `S:U`.
- **10.0** for vsftpd — unauthenticated, low complexity, and the daemon runs as
  root, so `S:C`. All three conditions must hold before 10.0 is defensible.

## ATT&CK mapping

Every finding maps to a technique. The mapping is not decoration: it places a
finding inside an intrusion sequence, which is what lets a reader judge whether a
low-severity finding is actually a stepping stone.

| Technique | ID | Used by |
|---|---|---|
| Exploit Public-Facing Application | [T1190](https://attack.mitre.org/techniques/T1190/) | vsftpd, UnrealIRCd |
| Exploitation of Remote Services | [T1210](https://attack.mitre.org/techniques/T1210/) | Samba, distccd |
| Default Accounts | [T1078.001](https://attack.mitre.org/techniques/T1078/001/) | SSH |
| Sudo and Sudo Caching | [T1548.003](https://attack.mitre.org/techniques/T1548/003/) | SSH privilege escalation |
| Network Service Discovery | [T1046](https://attack.mitre.org/techniques/T1046/) | Enumeration phase |
| Software Discovery | [T1592.002](https://attack.mitre.org/techniques/T1592/002/) | Version disclosure |

## The convention that matters most

**Never blur identification into exploitation.**

An exposure finding and an exploitation finding are different claims. Report 05
(distccd) rates a service High based on its properties and states in its evidence
table that command execution was *not tested*. That is a weaker-looking report than
one claiming a shell, and it is the correct one.

A rating with the basis written down survives a follow-up question. An invented
terminal transcript does not.

## What this methodology does not give you

- **No coverage of modern targets.** Metasploitable 2 dates from 2009. Nothing here
  demonstrates current exploit development.
- **No evasion testing.** No AV, EDR, or network detection is in the path.
- **No Active Directory, Windows, or cloud.** Linux services only.
- **Heavy reliance on Metasploit.** The framework does the exploitation; the value
  here is the workflow and the judgement around it, not exploit authorship.
