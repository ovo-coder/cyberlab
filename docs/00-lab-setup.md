# 00 — Lab setup

## Topology

| Role | OS | Address | Notes |
|---|---|---|---|
| Attacker | Kali Linux | `192.168.253.129` | nmap, Metasploit, netcat |
| Target | Metasploitable 2 | `192.168.253.128` | Deliberately vulnerable |
| Network | VMware VMnet10 | `192.168.253.0/24` | Host-only, no uplink |

Static addresses. No DHCP. The absence of a default route is the isolation control,
and `scripts/verify_isolation.sh` checks for it explicitly rather than assuming it.

## Why host-only and not NAT

NAT is the default in most tutorials and is the wrong choice here.

| Mode | Behaviour | Verdict |
|---|---|---|
| NAT | VMs share the host's internet; target can reach the internet | **Wrong** — the target has egress |
| Bridged | VMs join the physical LAN; other devices can reach them | **Wrong** — the target is exposed to your network |
| Host-only | VMs talk only to each other and the host | **Correct** |

With NAT, the target's reverse shells come back from the host's NAT gateway
address, not the attacker VM — which silently changes how payloads behave and can
produce a session that appears to work for the wrong reason.

## Building the network

VMware's Virtual Network Editor is a GUI, so this part is manual. `scripts/lab_setup.sh`
prints the exact steps and then verifies the result.

1. VMware Workstation → **Edit** → **Virtual Network Editor**
2. **Change Settings** (needs admin)
3. **Add Network** → select `VMnet10`
4. Set to **Host-only**
5. Uncheck **Connect a host virtual adapter to this network**
6. No NAT, no DHCP — static addressing keeps the reports reproducible
7. Apply

Then for each VM: **VM → Settings → Network Adapter → Custom: VMnet10**.

## Addressing

Metasploitable 2 defaults to DHCP. Set it static so the address in the reports stays
valid:

```bash
# on Metasploitable, as root
ifconfig eth0 192.168.253.128 netmask 255.255.255.0 up
```

Kali:

```bash
ip addr add 192.168.253.129/24 dev eth0
ip link set eth0 up
```

Do **not** add a default gateway. If one already exists, remove it:

```bash
ip route del default
```

## Verifying isolation

```bash
./scripts/verify_isolation.sh
```

Must print:

```
Isolation confirmed. Safe to proceed.
```

If it does not, read its output. Each failure names the specific problem. The script
has no override flag on purpose — an isolation check you can bypass is not a check.

## Reconnaissance

```bash
# who is on the segment
nmap -sn 192.168.253.0/24

# every port, with versions and default scripts
nmap -p- -sV -sC 192.168.253.128

# the five services this lab targets
nmap -p 21,22,139,445,3632,6667 -sV 192.168.253.128
```

A full `-p-` sweep rather than a top-1000 scan: practice targets often hide services
on unusual ports, and the port list is a finding in itself.

## Snapshots

Take a snapshot of Metasploitable **before** the first exploit and revert after each
run. Several of these exploits leave state behind — a spawned backdoor listener, an
added session — and a dirty target makes the next result uninterpretable.

```
VM → Snapshot → Take Snapshot → "clean"
```

After each run: `VM → Snapshot → Revert to "clean"`.

## Common failures

| Symptom | Cause | Fix |
|---|---|---|
| `verify_isolation.sh`: "default route present" | VM is on NAT | Switch adapter to VMnet10 host-only |
| "no interface inside 192.168.253.0/24" | Wrong subnet | Set `LAB_SUBNET` to match, or re-address the VM |
| Reverse shell never opens | `LHOST` wrong, or NAT in the path | Host-only network; let the script auto-detect `LHOST` |
| `ssh` refuses "no matching key exchange" | OpenSSH 4.7 is too old for modern defaults | Add `-oKexAlgorithms=+diffie-hellman-group1-sha1` |
| Target unreachable after reboot | Metasploitable reverted to DHCP | Re-apply the static address |
