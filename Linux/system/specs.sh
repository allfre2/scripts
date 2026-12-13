#!/usr/bin/env bash

# Print a human-readable Markdown inventory of the current Linux system.
set -u

usage() {
  cat <<'EOF'
Usage: specs.sh [--discrete]

  --discrete  Print only the OS, processor, memory, swap, and disk
              capacity needed to decide whether software can run.
  -h, --help  Show this help.
EOF
}

have_cmd() {
  command -v "$1" >/dev/null 2>&1
}

heading() {
  printf '\n## %s\n' "$1"
}

subheading() {
  printf '\n### %s\n' "$1"
}

code_block() {
  local title="$1"
  local output="$2"

  subheading "$title"
  printf '~~~text\n%s\n~~~\n' "$output"
}

show_command() {
  local title="$1"
  shift
  local output status

  if ! have_cmd "$1"; then
    code_block "$title" "(command unavailable: $1)"
    return
  fi

  output="$("$@" 2>&1)"
  status=$?
  if [[ -z "$output" ]]; then
    output="(command produced no output, exit status $status)"
  fi
  code_block "$title" "$output"
}

os_release_value() {
  local key="$1"
  local value

  value="$(sed -n "s/^${key}=//p" /etc/os-release 2>/dev/null | head -n 1)"
  value="${value#\"}"
  value="${value%\"}"
  value="${value#\'}"
  value="${value%\'}"
  printf '%s' "${value:-unknown}"
}

md_table_value() {
  printf '%s' "$1" | sed 's/|/\\|/g' | tr '\n' ' '
}

discrete_summary() {
  local cpu_model cpu_count cpu_cores cpu_sockets cpu_threads
  local physical_cores memory_total memory_available swap_total swap_available
  local free_output

  printf '# Linux Runtime Capability Summary\n'
  printf '\n_Generated on %s._\n' "$(date '+%Y-%m-%d %H:%M:%S %Z')"

  heading 'Operating System'
  printf '\n- **OS:** %s\n' "$(md_table_value "$(os_release_value NAME)")"
  printf '%s\n' "- **OS version:** $(md_table_value "$(os_release_value VERSION_ID)")"

  heading 'Processor'
  if have_cmd lscpu; then
    cpu_model="$(lscpu | sed -n 's/^Model name:[[:space:]]*//p' | head -n 1)"
    cpu_count="$(lscpu | sed -n 's/^CPU(s):[[:space:]]*//p' | head -n 1)"
    cpu_cores="$(lscpu | sed -n 's/^Core(s) per socket:[[:space:]]*//p' | head -n 1)"
    cpu_sockets="$(lscpu | sed -n 's/^Socket(s):[[:space:]]*//p' | head -n 1)"
    cpu_threads="$(lscpu | sed -n 's/^Thread(s) per core:[[:space:]]*//p' | head -n 1)"
    if [[ "$cpu_cores" =~ ^[0-9]+$ && "$cpu_sockets" =~ ^[0-9]+$ ]]; then
      physical_cores=$((cpu_cores * cpu_sockets))
    else
      physical_cores="unknown"
    fi
    printf '\n- **Model:** %s\n' "$(md_table_value "${cpu_model:-unknown}")"
    printf '%s\n' "- **Logical CPUs:** $(md_table_value "${cpu_count:-unknown}")"
    printf '%s\n' "- **Physical cores:** $(md_table_value "$physical_cores")"
    printf '%s\n' "- **Threads per core:** $(md_table_value "${cpu_threads:-unknown}")"
  else
    code_block 'Processor' "(lscpu command unavailable)"
  fi

  heading 'Memory'
  if have_cmd free; then
    free_output="$(free --human --wide)"
    memory_total="$(awk '/^Mem:/ {print $2}' <<< "$free_output")"
    memory_available="$(awk '/^Mem:/ {print $7}' <<< "$free_output")"
    swap_total="$(awk '/^Swap:/ {print $2}' <<< "$free_output")"
    swap_available="$(awk '/^Swap:/ {print $4}' <<< "$free_output")"
    printf '\n- **Memory total:** %s\n' "$(md_table_value "${memory_total:-unknown}")"
    printf '%s\n' "- **Memory available:** $(md_table_value "${memory_available:-unknown}")"
    printf '%s\n' "- **Swap total:** $(md_table_value "${swap_total:-unknown}")"
    printf '%s\n' "- **Swap available:** $(md_table_value "${swap_available:-unknown}")"
  else
    code_block 'Memory and Swap' "(free command unavailable)"
  fi

  heading 'Available Storage'
  if have_cmd df; then
    code_block 'Filesystem Capacity' "$(df --human-readable --print-type --exclude-type=tmpfs --exclude-type=devtmpfs --exclude-type=squashfs --exclude-type=efivarfs)"
  else
    code_block 'Filesystem Capacity' "(df command unavailable)"
  fi

  printf '\n'
}

case "${1:-}" in
  "")
    ;;
  --discrete)
    if [[ $# -ne 1 ]]; then
      printf 'Error: --discrete cannot be combined with other arguments.\n' >&2
      usage >&2
      exit 2
    fi
    discrete_summary
    exit 0
    ;;
  -h|--help)
    usage
    exit 0
    ;;
  *)
    printf 'Error: unknown argument: %s\n' "$1" >&2
    usage >&2
    exit 2
    ;;
esac

printf '# Linux Laptop Hardware and OS Summary\n'
printf '\n_Generated on %s by `%s`._\n' "$(date '+%Y-%m-%d %H:%M:%S %Z')" "$0"

heading 'Operating System'
printf '\n- **OS:** %s\n' "$(md_table_value "$(os_release_value PRETTY_NAME)")"
printf '%s\n' "- **Distribution ID:** $(md_table_value "$(os_release_value ID)")"
printf '%s\n' "- **Version:** $(md_table_value "$(os_release_value VERSION_ID)")"
printf '%s\n' "- **Kernel:** $(md_table_value "$(uname -sr)")"
printf '%s\n' "- **Architecture:** $(md_table_value "$(uname -m)")"
printf '%s\n' "- **Init process:** $(md_table_value "$(ps -p 1 -o comm= 2>/dev/null | xargs || printf 'unknown')")"
printf '%s\n' "- **Uptime:** $(md_table_value "$(uptime -p 2>/dev/null || printf 'unknown')")"
printf '%s\n' "- **Boot time:** $(md_table_value "$(uptime -s 2>/dev/null || printf 'unknown')")"

if [[ -r /etc/os-release ]]; then
  code_block 'OS Release File' "$(cat /etc/os-release)"
fi

if have_cmd systemd; then
  show_command 'Systemd Version' systemd --version
fi
if have_cmd ldd; then
  show_command 'C Library Version' ldd --version
fi

heading 'Processor'
if have_cmd lscpu; then
  show_command 'CPU Summary' lscpu
  show_command 'CPU Topology' lscpu --extended=CPU,NODE,SOCKET,CORE,L1D:CACHE,L1I:CACHE,L2:CACHE,L3:CACHE
else
  code_block 'CPU Summary' "(lscpu command unavailable)"
fi
if [[ -r /proc/cpuinfo ]]; then
  code_block 'CPU Flags and Microcode' "$(grep -E '^(vendor_id|model name|cpu MHz|cpu cores|siblings|cache size|microcode|flags)[[:space:]]*:' /proc/cpuinfo | sort -u)"
fi

heading 'Memory'
if have_cmd free; then
  show_command 'Physical Memory and Swap' free --human --wide
fi
if [[ -r /proc/meminfo ]]; then
  code_block 'Kernel Memory Information' "$(cat /proc/meminfo)"
fi
if have_cmd dmidecode; then
  show_command 'Physical Memory Modules' dmidecode --type memory
else
  code_block 'Physical Memory Modules' "(dmidecode command unavailable)"
fi

heading 'Swap'
if have_cmd swapon; then
  show_command 'Active Swap Devices' swapon --show --bytes --output NAME,TYPE,SIZE,USED,PRIO
fi
if [[ -r /proc/swaps ]]; then
  code_block 'Kernel Swap Table' "$(cat /proc/swaps)"
fi
if have_cmd zramctl; then
  show_command 'ZRAM Devices' zramctl --output NAME,DISKSIZE,DATA,COMPR-TOTAL,ALGORITHM,STREAMS,MOUNTPOINT
fi

heading 'Storage and Filesystems'
if have_cmd lsblk; then
  show_command 'Block Devices' lsblk --all --bytes --output NAME,KNAME,PATH,TYPE,FSTYPE,FSVER,LABEL,UUID,FSAVAIL,FSUSE%,MOUNTPOINTS,SIZE,ROTA,TRAN,MODEL,SERIAL,REV,VENDOR,WWN,HCTL
  show_command 'Physical Disk Details' lsblk --nodeps --bytes --output NAME,PATH,TYPE,SIZE,ROTA,TRAN,MODEL,SERIAL,REV,VENDOR,WWN,HCTL
fi
if have_cmd df; then
  show_command 'Available Disk Space' df --human-readable --print-type --exclude-type=tmpfs --exclude-type=devtmpfs --exclude-type=squashfs
fi
if have_cmd findmnt; then
  show_command 'Mounted Filesystems' findmnt --all --bytes --list --output TARGET,SOURCE,FSTYPE,OPTIONS,SIZE,USED,AVAIL,USE%
fi

if have_cmd udevadm && have_cmd lsblk; then
  subheading 'Disk Udev Properties'
  while IFS= read -r device; do
    [[ -n "$device" ]] || continue
    printf '\n~~~text\n'
    printf '# %s\n' "$device"
    udevadm info --query=property --name="$device" 2>&1 |
      grep -E '^ID_(BUS|MODEL|MODEL_ENC|MODEL_ID|SERIAL|SERIAL_SHORT|REVISION|TYPE|VENDOR|VENDOR_ENC|VENDOR_ID|PART_TABLE|FS_TYPE|FS_LABEL|FS_UUID|WWN|PATH)' ||
      printf '(no matching udev properties)\n'
    printf '~~~\n'
  done < <(lsblk --nodeps --noheadings --paths 2>/dev/null)
fi

heading 'Graphics and Display'
if have_cmd lspci; then
  show_command 'PCI Graphics Devices' lspci -nnk
fi
if have_cmd nvidia-smi; then
  show_command 'NVIDIA GPU' nvidia-smi
fi
if have_cmd rocm-smi; then
  show_command 'AMD GPU' rocm-smi --showallinfo
fi
if have_cmd glxinfo; then
  show_command 'OpenGL Information' glxinfo -B
fi
if have_cmd vulkaninfo; then
  show_command 'Vulkan Information' vulkaninfo --summary
fi

heading 'Networking'
if have_cmd ip; then
  show_command 'Network Interfaces' ip --brief --details link show
  show_command 'IP Addresses' ip --brief address show
  show_command 'Routing Table' ip route show table all
  show_command 'Neighbor Table' ip neighbor show
fi
if have_cmd iw; then
  show_command 'Wireless Devices' iw dev
fi
if have_cmd rfkill; then
  show_command 'Wireless Radio State' rfkill list
fi

heading 'USB and PCI Hardware'
if have_cmd lsusb; then
  show_command 'USB Devices' lsusb
  show_command 'USB Topology' lsusb --tree
fi
if have_cmd lspci; then
  show_command 'PCI Devices' lspci -nnvv
fi

heading 'Power, Battery, and Sensors'
if have_cmd upower; then
  show_command 'Power Devices' upower --enumerate
  while IFS= read -r device; do
    [[ -n "$device" ]] || continue
    show_command "Power Device $device" upower --show-info "$device"
  done < <(upower --enumerate 2>/dev/null)
fi
if [[ -d /sys/class/power_supply ]]; then
  for supply in /sys/class/power_supply/*; do
    [[ -e "$supply" ]] || continue
    code_block "Power Supply $(basename "$supply")" "$(cat "$supply"/uevent 2>/dev/null)"
  done
fi
if have_cmd sensors; then
  show_command 'Hardware Sensors' sensors
fi

heading 'Virtualization and Container Detection'
if have_cmd systemd-detect-virt; then
  show_command 'Virtualization Type' systemd-detect-virt
fi
if have_cmd virt-what; then
  show_command 'Virtualization Detection' virt-what
fi

heading 'Additional Hardware Inventory'
if have_cmd lshw; then
  show_command 'Lshw Hardware Inventory' lshw -short
fi
if have_cmd hwinfo; then
  show_command 'Hwinfo Short Inventory' hwinfo --short
fi
if have_cmd inxi; then
  show_command 'Inxi System Inventory' inxi --full --verbosity 8
fi

printf '\n'
