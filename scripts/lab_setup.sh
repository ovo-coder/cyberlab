#!/usr/bin/env bash
#
# lab_setup.sh — create the isolated host-only network for cyberlab.
#
# This script does NOT start exploits and does NOT need root for the checks.
# It prepares the environment and then verifies it, calling verify_isolation.sh
# at the end so the two always agree.
#
# VMware Workstation's Virtual Network Editor is a GUI, so this script cannot
# create the VMnet for you. What it can do — and does — is:
#   1. detect which VMnet IDs are already in use
#   2. report the host's interfaces and subnets
#   3. give exact, copy-pasteable steps for the GUI part
#   4. verify the result
#
# Author: Lennox Nyemba
# Licence: MIT

set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_SUBNET="${LAB_SUBNET:-192.168.253.0/24}"
TARGET_IP="${TARGET_IP:-192.168.253.128}"

if [ -t 1 ]; then
    CYAN=$'\033[36m'; BOLD=$'\033[1m'; OFF=$'\033[0m'; DIM=$'\033[2m'
else
    CYAN=''; BOLD=''; OFF=''; DIM=''
fi

step() { printf '\n%s%s%s\n' "$CYAN$BOLD" "$1" "$OFF"; }
note() { printf '  %s%s%s\n' "$DIM" "$1" "$OFF"; }

printf '%scyberlab — lab setup%s\n' "$BOLD" "$OFF"
printf 'subnet: %s   target: %s\n' "$LAB_SUBNET" "$TARGET_IP"

# --- 1. current interfaces --------------------------------------------------
step "1. Host interfaces"
if command -v ip >/dev/null 2>&1; then
    ip -o -4 addr show 2>/dev/null | awk '{
        iface=$2; cidr=$4;
        printf "  %-12s %s\n", iface, cidr
    }'
else
    note "ip not available — on Windows, run this on the Kali VM, not the host"
    note "Windows equivalent:  ipconfig"
fi

# --- 2. VMnet inventory -----------------------------------------------------
step "2. Existing VMnet subnets"
note "VMware stores these under VMware Workstation; scan the config if present."
CONF_CANDIDATES=(
    "/etc/vmware/vmnet8/nat/nat.conf"
    "/etc/vmware/vmnet1/dhcpd/dhcpd.conf"
)
FOUND_CONF=0
for c in "${CONF_CANDIDATES[@]}"; do
    if [ -r "$c" ]; then
        FOUND_CONF=1
        note "found: $c"
    fi
done
if [ "$FOUND_CONF" -eq 0 ]; then
    note "no VMware config readable from here (expected if you run this in Bash"
    note "on the Windows host rather than inside a VM)"
fi

# --- 3. GUI instructions ----------------------------------------------------
step "3. Create the lab network (VMware GUI)"
cat <<EOF
  These steps cannot be scripted — VMware's Virtual Network Editor is a GUI.
  Do this once:

    a. VMware Workstation  ->  Edit  ->  Virtual Network Editor
    b. Click "Change Settings" (needs admin) to make the panel editable
    c. Click "Add Network..." and pick an unused VMnet (VMnet10 is the
       convention used throughout these reports)
    d. Set it to "Host-only"
    e. Uncheck "Connect a host virtual adapter to this network"
       (this stops your own machine joining the lab)
    f. Ensure no "NAT" and no "DHCP" while you are learning the networking —
       static addresses make the reports reproducible
    g. Apply

  Then, for each VM:  VM -> Settings -> Network Adapter -> Custom: VMnet10
EOF

# --- 4. verify --------------------------------------------------------------
step "4. Verify"
if [ -x "${HERE}/verify_isolation.sh" ]; then
    LAB_SUBNET="$LAB_SUBNET" TARGET_IP="$TARGET_IP" "${HERE}/verify_isolation.sh"
    RC=$?
else
    note "verify_isolation.sh not found next to this script"
    RC=2
fi

step "Next"
if [ "$RC" -eq 0 ]; then
    printf '  Isolation confirmed. Move on to reconnaissance:\n\n'
    printf '    nmap -sn %s\n' "$LAB_SUBNET"
    printf '    nmap -p- -sV %s\n\n' "$TARGET_IP"
    printf '  Then, one exploit at a time:\n\n'
    printf '    ./scripts/run_exploit.sh --target %s --exploit vsftpd --dry-run\n' "$TARGET_IP"
else
    printf '  Isolation not confirmed — re-read step 3, then run this again.\n'
fi

exit "$RC"
