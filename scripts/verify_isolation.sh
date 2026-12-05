#!/usr/bin/env bash
#
# verify_isolation.sh — refuse to let you attack a network you don't own.
#
# This script runs BEFORE any exploit. It answers one question:
#   "Is this machine on an isolated lab network with no route to the internet?"
#
# Exit codes:
#   0  isolation confirmed — safe to proceed
#   1  isolation could NOT be confirmed — do not proceed
#   2  usage / environment error
#
# Design note: this fails closed. Anything it cannot positively verify is
# treated as a failure. An isolation check that passes when it is confused
# is worse than no check at all.
#
# Author: Lennox Nyemba
# Licence: MIT

set -uo pipefail

# --- expected lab parameters ------------------------------------------------
LAB_SUBNET="${LAB_SUBNET:-192.168.253.0/24}"
TARGET_IP="${TARGET_IP:-192.168.253.128}"
ALLOW_LOOPBACK_ONLY=1

# --- output helpers ---------------------------------------------------------
if [ -t 1 ]; then
    RED=$'\033[31m'; GREEN=$'\033[32m'; YELLOW=$'\033[33m'; BOLD=$'\033[1m'; OFF=$'\033[0m'
else
    RED=''; GREEN=''; YELLOW=''; BOLD=''; OFF=''
fi

pass() { printf '  %sPASS%s  %s\n' "$GREEN" "$OFF" "$1"; }
fail() { printf '  %sFAIL%s  %s\n' "$RED" "$OFF" "$1"; FAILURES=$((FAILURES + 1)); }
warn() { printf '  %sWARN%s  %s\n' "$YELLOW" "$OFF" "$1"; }
head_() { printf '\n%s%s%s\n' "$BOLD" "$1" "$OFF"; }

FAILURES=0

# --- subnet matching -------------------------------------------------------
# Returns 0 if $2 falls inside $1 (a CIDR such as 192.168.253.0/24).
#
# Note: a naive substring test on the network address is wrong here. For
# 192.168.253.0/24 it would look for the literal "192.168.253.0", which a
# host at .129 does not contain. Compare the leading octets implied by the
# prefix length instead.
in_subnet() {
    local subnet="$1" ipaddr="$2"
    local base="${subnet%/*}" plen="${subnet#*/}"
    local octets=$(( plen / 8 ))
    [ "$octets" -lt 1 ] && octets=1
    local prefix
    prefix=$(printf '%s' "$base" | cut -d. -f1-"$octets")
    case "$ipaddr" in
        "$prefix".*) return 0 ;;
        *) return 1 ;;
    esac
}

# --- 0. usage ---------------------------------------------------------------
usage() {
    cat <<EOF
verify_isolation.sh — confirm this host is on an isolated lab network

Usage:
  ./verify_isolation.sh                 # check current environment
  ./verify_isolation.sh --help          # this message

Environment overrides:
  LAB_SUBNET   expected lab subnet   (default: ${LAB_SUBNET})
  TARGET_IP    expected target host  (default: ${TARGET_IP})

Exit code 0 means isolation was positively confirmed.
Any other result means: do not run exploits.
EOF
}

case "${1:-}" in
    -h|--help) usage; exit 0 ;;
    "") ;;
    *) printf 'Unknown argument: %s\n\n' "$1" >&2; usage; exit 2 ;;
esac

# --- 1. dependency check ----------------------------------------------------
head_ "0. Prerequisites"

MISSING=0
for bin in ip ping; do
    if command -v "$bin" >/dev/null 2>&1; then
        pass "$bin available"
    else
        fail "$bin not found — cannot verify isolation without it"
        MISSING=1
    fi
done

if [ "$MISSING" -eq 1 ]; then
    printf '\n%sCannot verify isolation. Refusing to continue.%s\n' "$RED" "$OFF" >&2
    exit 1
fi

# --- 2. no default route ----------------------------------------------------
head_ "1. Default route"

# A lab host should have no default gateway. If one exists, traffic can leave.
if ip route show default 2>/dev/null | grep -q .; then
    ROUTE=$(ip route show default | head -1)
    fail "default route present: ${ROUTE}"
    warn "traffic can leave this network — lab is NOT isolated"
else
    pass "no default route (no path off this network)"
fi

# --- 3. expected interface on the lab subnet -------------------------------
head_ "2. Lab interface"

MYIP=""
IFACE=""
if command -v ip >/dev/null 2>&1; then
    # ip -o -4 addr show format:
    #   3: eth0    inet 192.168.253.129/24 brd ... scope global eth0
    #   $2 = iface, $4 = addr/prefix
    while read -r _ ifc _ cidr _; do
        [ -n "${cidr:-}" ] || continue
        candidate="${cidr%%/*}"
        if in_subnet "$LAB_SUBNET" "$candidate"; then
            IFACE="$ifc"
            MYIP="$candidate"
            break
        fi
    done <<EOF
$(ip -o -4 addr show 2>/dev/null)
EOF
fi

if [ -n "$MYIP" ]; then
    pass "${IFACE} has ${MYIP} (inside ${LAB_SUBNET})"
else
    fail "no interface inside ${LAB_SUBNET}"
    warn "set LAB_SUBNET to match your lab, e.g. LAB_SUBNET=10.0.0.0/24"
fi

# --- 4. internet reachability (the important one) --------------------------
head_ "3. Internet egress"

# We test a few well-known addresses. Any success means egress exists.
EGRESS_FOUND=0

if command -v curl >/dev/null 2>&1; then
    # --max-time keeps this fast; a blocked route usually times out.
    if curl -s --max-time 4 --connect-timeout 3 -o /dev/null https://1.1.1.1 2>/dev/null; then
        EGRESS_FOUND=1
        fail "reached 1.1.1.1 over HTTPS — internet egress exists"
    else
        pass "no HTTPS egress to 1.1.1.1"
    fi
else
    warn "curl not installed — falling back to ping"
fi

# Independent probe: ping, which catches cases where only TCP/443 is filtered.
if ping -c 1 -W 2 "$TARGET_IP" >/dev/null 2>&1; then
    pass "target ${TARGET_IP} responds to ping (lab reachable)"
else
    warn "target ${TARGET_IP} did not respond to ping"
    warn "either the VM is powered off, or the address is wrong"
fi

# A pure-internet address that is not the target: if this answers, we are online.
if ping -c 1 -W 2 8.8.8.8 >/dev/null 2>&1; then
    EGRESS_FOUND=1
    fail "8.8.8.8 responded — this host has internet access"
else
    pass "8.8.8.8 unreachable"
fi

# --- 5. target is a lab address -------------------------------------------
head_ "4. Target address sanity"

if printf '%s' "$TARGET_IP" | grep -qE '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)'; then
    pass "${TARGET_IP} is in a private (RFC 1918) range"
else
    fail "${TARGET_IP} is NOT a private address"
    warn "refusing to accept a public target — this is how people accidentally attack strangers"
fi

# --- verdict ---------------------------------------------------------------
printf '\n%s%s%s\n' "$BOLD" "──────────── result ────────────" "$OFF"

if [ "$FAILURES" -eq 0 ] && [ "$EGRESS_FOUND" -eq 0 ]; then
    printf '%sIsolation confirmed. Safe to proceed.%s\n\n' "$GREEN$BOLD" "$OFF"
    exit 0
fi

printf '%sIsolation NOT confirmed (%d failure(s)).%s\n' "$RED$BOLD" "$FAILURES" "$OFF"
cat <<'EOF'

Refusing to continue. Before running any exploit:

  1. VMware → Edit → Virtual Network Editor → select VMnet → Host-only
  2. Set both VMs' network adapters to "Custom: VMnet<your lab>"
  3. Disconnect the host's own internet if you want a hard boundary
  4. Re-run this script until every check passes

If you are certain the environment is correct and a check is too strict,
do not bypass the script — fix the environment, or change the check in a
commit so the reason is recorded.
EOF
exit 1
