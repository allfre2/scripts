#!/usr/bin/env bash
set -u

# AI generated ... :/

BASELINE_FILE="${BASELINE_FILE:-$HOME/.config/lan-check/known_lan_macs.txt}"
SUSPICIOUS_FINDINGS=()
WARNINGS=()

if [[ -t 1 ]]; then
  C_BOLD=$'\033[1m'
  C_CYAN=$'\033[1;36m'
  C_RESET=$'\033[0m'
else
  C_BOLD=""
  C_CYAN=""
  C_RESET=""
fi

add_finding() {
  SUSPICIOUS_FINDINGS+=("$1")
}

add_warning() {
  WARNINGS+=("$1")
}

have_cmd() {
  command -v "$1" >/dev/null 2>&1
}

format_table() {
  if have_cmd column; then
    column -t
  else
    cat
  fi
}

section() {
  echo ""
  printf '%s%s%s\n' "$C_CYAN" "============================================================" "$C_RESET"
  printf '%s%s%s\n' "$C_BOLD$C_CYAN" "$1" "$C_RESET"
  printf '%s%s%s\n' "$C_CYAN" "============================================================" "$C_RESET"
}

section "1. HOST & NETWORK OVERVIEW"
hostname -f 2>/dev/null || hostname
uname -a
echo "--- Interfaces & IPs ---"
ip -br addr show 2>/dev/null || ifconfig -a 2>/dev/null
echo "--- Default Route ---"
ip route show default 2>/dev/null || true

DEFAULT_IFACE="$(ip route show default 2>/dev/null | awk '/default/ {print $5; exit}')"
DEFAULT_CIDR="$(ip -o -f inet addr show dev "$DEFAULT_IFACE" 2>/dev/null | awk '{print $4; exit}')"
echo "Detected default interface: ${DEFAULT_IFACE:-unknown} | CIDR: ${DEFAULT_CIDR:-unknown}"

section "2. ACTIVE SESSIONS, LOGINS & SSH KEYS"
if have_cmd w; then
  w | format_table
elif have_cmd who; then
  who -a | format_table
fi

echo "--- Recent Logins (last -n 15) ---"
if have_cmd last; then
  last -n 15 -a 2>/dev/null | format_table || true
fi

if have_cmd journalctl; then
  echo "--- Recent SSH Auth Events (last 20) ---"
  journalctl -u ssh -u sshd -n 20 --no-pager 2>/dev/null || true
  echo "--- Recent sudo Events (last 20) ---"
  journalctl _COMM=sudo -n 20 --no-pager 2>/dev/null || true
fi

while read -r keyfile; do
  [ -f "$keyfile" ] || continue
  perms="$(stat -c '%a' "$keyfile" 2>/dev/null || true)"
  if [ -n "$perms" ] && [ "$perms" != "600" ] && [ "$perms" != "644" ]; then
    add_warning "SSH authorized_keys has loose permissions ($perms): $keyfile"
  fi
  while IFS= read -r line; do
    case "$line" in
      ""|\#*) continue ;;
    esac
    echo "Key in $keyfile: ${line:0:90}..."
  done < "$keyfile"
done < <(find /home /root -type f -name "authorized_keys" 2>/dev/null || true)

section "3. LISTENING PORTS & ESTABLISHED CONNECTIONS"
if have_cmd ss; then
  echo "--- Listening TCP/UDP Sockets ---"
  ss -tulnp 2>/dev/null | format_table || ss -tuln 2>/dev/null | format_table || true

  echo "--- Established Connections ---"
  ss -tnp state established 2>/dev/null | format_table || ss -tn state established 2>/dev/null | format_table || true

  # Flag listeners bound to 0.0.0.0 or [::] on non-standard high ports
  while read -r proto state recvq sendq local_addr peer_addr proc_info; do
    [ "$state" = "LISTEN" ] || continue
    case "$local_addr" in
      0.0.0.0:*|\[::\]:*|\*:*)
        port="${local_addr##*:}"
        if [[ "$port" =~ ^[0-9]+$ ]] && [ "$port" -ge 1024 ] && [ "$port" -ne 8080 ] && [ "$port" -ne 4200 ]; then
          add_warning "Wildcard listener on high port $local_addr (${proc_info:-unknown process})"
        fi
        ;;
    esac
  done < <(ss -tlnp 2>/dev/null | tail -n +2)

  # Flag established connections to non-RFC1918 / non-loopback / non-link-local peers
  while read -r line; do
    peer_addr="$(echo "$line" | awk '{print $5}')"
    peer_ip="${peer_addr%:*}"
    peer_ip="${peer_ip#[}"
    peer_ip="${peer_ip%]}"
    case "$peer_ip" in
      127.*|::1|10.*|192.168.*|fe80:*|"") continue ;;
      172.*)
        second_octet="$(echo "$peer_ip" | cut -d. -f2)"
        if [[ "$second_octet" =~ ^[0-9]+$ ]] && [ "$second_octet" -ge 16 ] && [ "$second_octet" -le 31 ]; then
          continue
        fi
        ;;
    esac
    add_warning "Established connection to external IP $peer_addr -> $line"
  done < <(ss -tnp state established 2>/dev/null | tail -n +2)
else
  add_warning "'ss' command not found; skipping socket inspection."
fi

section "5. PERSISTENCE (CRON & SYSTEMD TIMERS)"
ls -la /etc/cron* /var/spool/cron/crontabs 2>/dev/null || true
if have_cmd systemctl; then
  systemctl list-timers --all --no-pager 2>/dev/null | format_table || true
fi

section "6. LAN RECONNAISSANCE & DEVICE BASELINE"
CURRENT_NEIGHBORS="$(mktemp)"
trap 'rm -f "$CURRENT_NEIGHBORS"' EXIT

if have_cmd ip; then
  ip neigh show 2>/dev/null | tee "$CURRENT_NEIGHBORS" | format_table || true
  awk '/lladdr/ {
    ip=$1; mac=""; state=$NF;
    for (i=1; i<=NF; i++) if ($i=="lladdr") mac=$(i+1);
    if (mac != "") printf "%-16s %-18s %s\n", ip, tolower(mac), state;
  }' "$CURRENT_NEIGHBORS" | sort -u > "${CURRENT_NEIGHBORS}.parsed"

  echo "--- Discovered IP / MAC Entries ---"
  cat "${CURRENT_NEIGHBORS}.parsed"

  if [ -f "$BASELINE_FILE" ]; then
    awk '{print tolower($1), tolower($2)}' "$BASELINE_FILE" | sort -u > "${CURRENT_NEIGHBORS}.base"
    awk '{print $1, $2}' "${CURRENT_NEIGHBORS}.parsed" | sort -u > "${CURRENT_NEIGHBORS}.curr"

    while read -r line; do
      [ -z "$line" ] && continue
      add_finding "New or changed LAN IP/MAC not in baseline ($BASELINE_FILE): $line"
    done < <(comm -13 "${CURRENT_NEIGHBORS}.base" "${CURRENT_NEIGHBORS}.curr")
  else
    add_warning "No LAN baseline file found at $BASELINE_FILE. Save one with: ip neigh show | awk '/lladdr/ {for(i=1;i<=NF;i++) if(\$i==\"lladdr\") print \$1, tolower(\$(i+1))}' | sort -u > \"$BASELINE_FILE\""
  fi
fi

if [ -n "$DEFAULT_CIDR" ] && [ "$DEFAULT_CIDR" != "unknown" ]; then
  if have_cmd arp-scan && [ -n "$DEFAULT_IFACE" ]; then
    echo "--- Active ARP Scan ($DEFAULT_IFACE) ---"
    arp-scan --interface="$DEFAULT_IFACE" --localnet 2>/dev/null || add_warning "arp-scan required elevated privileges or failed."
  elif have_cmd nmap; then
    echo "--- Active Ping/ARP Sweep ($DEFAULT_CIDR) ---"
    nmap -sn "$DEFAULT_CIDR" 2>/dev/null || add_warning "nmap scan required elevated privileges or failed."
  else
    add_warning "Neither 'arp-scan' nor 'nmap' is installed for active subnet discovery."
  fi
fi

section "7. POSSIBLE PORT SCAN SIGNALS"
if have_cmd journalctl; then
  SCAN_HITS="$(journalctl -k --since "24 hours ago" --no-pager 2>/dev/null | grep -E "UFW BLOCK|IN=.*OUT=.*SRC=" || true)"
  if [ -n "$SCAN_HITS" ]; then
    TOP_SCANNERS="$(echo "$SCAN_HITS" | sed -n 's/.*SRC=\([^ ]*\).*/\1/p' | sort | uniq -c | sort -nr | head -n 10)"
    echo "--- Top Blocked/Logged Source IPs (last 24h) ---"
    echo "$TOP_SCANNERS"
    while read -r count src_ip; do
      [ -z "$count" ] && continue
      if [ "$count" -ge 50 ]; then
        add_finding "High volume of blocked/logged packets ($count in 24h) from source IP $src_ip (possible port scan)"
      fi
    done <<< "$TOP_SCANNERS"
  else
    echo "No firewall/kernel packet-drop logs found via journalctl in the last 24h."
  fi
fi

section "8. HOST SECURITY BASELINE"
if have_cmd ufw; then
  ufw status 2>/dev/null || true
fi
echo "--- Accounts With UID 0 or Interactive Shells ---"
awk -F: '($3 == 0 || $7 !~ /(nologin|false)$/) {print $1, "uid=" $3, "shell=" $7}' /etc/passwd 2>/dev/null || true

section "FINAL SUSPICIOUS ACTIVITY SUMMARY"
if [ "${#SUSPICIOUS_FINDINGS[@]}" -eq 0 ] && [ "${#WARNINGS[@]}" -eq 0 ]; then
  echo "[OK] No suspicious findings or baseline warnings detected."
  exit 0
fi

if [ "${#SUSPICIOUS_FINDINGS[@]}" -gt 0 ]; then
  echo ""
  echo "[!] SUSPICIOUS FINDINGS (${#SUSPICIOUS_FINDINGS[@]}):"
  for item in "${SUSPICIOUS_FINDINGS[@]}"; do
    echo "  - $item"
  done
fi

if [ "${#WARNINGS[@]}" -gt 0 ]; then
  echo ""
  echo "[*] WARNINGS / ITEMS TO REVIEW (${#WARNINGS[@]}):"
  for warn in "${WARNINGS[@]}"; do
    echo "  - $warn"
  done
fi

exit 1