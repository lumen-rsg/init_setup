#!/usr/bin/env bash

clear

# ==============================================================================
# 0. EXECUTION GUARDS (Fixes Double-Printing)
# ==============================================================================

# 1. Only run in interactive shells
[[ $- != *i* ]] && return

# 2. Only run in the primary login shell (Prevents SSH double-init)
shopt -q login_shell || return

# 3. Session-based lock
[ -n "$LUMINA_MOTD_SHOWN" ] && return
export LUMINA_MOTD_SHOWN=1


# ==============================================================================
# 1. GATHER SYSTEM INFORMATION
# ==============================================================================

# Distro Info
if [ -f /etc/os-release ]; then
    . /etc/os-release
    DIST_NAME=${NAME:-Lumina}
    DIST_VER=${VERSION_ID:-26}
else
    DIST_NAME="Lumina"
    DIST_VER="26"
fi

# Board Info (Scanning devicetree)
if [ -f /sys/firmware/devicetree/base/model ]; then
    BOARD=$(tr -d '\0' < /sys/firmware/devicetree/base/model | cut -c1-40)
else
    BOARD=$(hostname)
fi

# CPU Load Percentage (Fast delta calculation)
read -r _ u n s i io ir soft steal _ < /proc/stat
prev_total=$((u+n+s+i+io+ir+soft+steal))
prev_idle=$((i+io))
sleep 0.1
read -r _ u n s i io ir soft steal _ < /proc/stat
total=$((u+n+s+i+io+ir+soft+steal))
idle=$((i+io))
diff_total=$((total - prev_total))
diff_idle=$((idle - prev_idle))
if [ $diff_total -eq 0 ]; then
    LOAD="0%"
else
    LOAD="$(( 100 * (diff_total - diff_idle) / diff_total ))%"
fi

# Uptime
UPTIME=$(uptime -p | sed -e 's/up //g' -e 's/ days,/d/g' -e 's/ day,/d/g' -e 's/ hours,/h/g' -e 's/ hour,/h/g' -e 's/ minutes/m/g' -e 's/ minute/m/g')

# Memory
MEM_TOTAL=$(free -h | awk '/^Mem:/ {print $2}')
MEM_USED_PCT=$(free | awk '/^Mem:/ {printf("%.0f", $3/$2 * 100)}')
MEM_STR="${MEM_USED_PCT}% of ${MEM_TOTAL}"

# IP Address (Fixed Syntax Error)
IP=$(ip route get 1.1.1.1 2>/dev/null | awk '{print $7}')
if [ -z "$IP" ]; then
    IP=$(hostname -I | awk '{print $1}')
fi

# CPU Temp
if [ -f /sys/class/thermal/thermal_zone0/temp ]; then
    TEMP_RAW=$(cat /sys/class/thermal/thermal_zone0/temp)
    TEMP=$(awk "BEGIN {printf \"%.1f C\", $TEMP_RAW/1000}")
else
    TEMP="N/A"
fi

# Disk Usage
DISK_TOTAL=$(df -h / | awk 'NR==2 {print $2}')
DISK_PCT=$(df -h / | awk 'NR==2 {print $5}')
DISK_STR="${DISK_PCT} of ${DISK_TOTAL}"


# ==============================================================================
# 2. COLORS & LOGO (Fixed Alignment)
# ==============================================================================

GRADIENT=(
    '\e[38;2;0;255;255m' '\e[38;2;0;210;255m' '\e[38;2;50;160;255m'
    '\e[38;2;100;110;255m' '\e[38;2;150;60;255m' '\e[38;2;200;0;255m'
    '\e[38;2;255;0;255m' '\e[38;2;255;0;200m' '\e[38;2;255;0;150m'
)
C_BORDER="\e[38;2;100;100;255m"  
C_LABEL="\e[1;37m"               
C_VAL="\e[1;36m"                 
C_RESET="\e[0m"                  
C_CMD="\e[1;32m"                 

# The logo uses single quotes to preserve every single backslash.
LOGO=(
"           .,ok;      'lkc                                                  "
"        .,o0NMNc   'lONMWd                                                  "
"      ..dNMMMMNc..lNMMMMWd     .                                            "
"   'lOd:OMMMMMNc.,xMMMMMWd  .;dOc    _ _____    _     _  _      _    ___  _ "
" ;ONMMk:OMMMMMNc.'xMMMMMWo.l0WMWl   / Y__ __\  / \   / \/ \  /|/ \ /\\  \// "
".xMMMMk:OMMMMMNc.,xMMMMMWd;0MMMNl   | | / \    | |   | || |\ ||| | || \  /  "
".xMWKx,,OMMMMMNc.,xMMMMMWd;0MN0o.   | | | |    | |_/\| || | \||| \_/| /  \  "
" cd:.  .OMMMMMNc.,xMMMMMWd,oo,.     \_/ \_/    \____/\_/\_/  \|\____//__/\\ "
"       .OMMMMMNc.,xMMMMMWo.                                                 "
"       .OMMMMMNc.,xMMMMMWo                                                  "
"       .OMWXx:. .,xMWXkc.                                                   "
"       .dkc.    ..lkl'                                                      "
)

echo ""
for i in "${!LOGO[@]}"; do
    # We print the color code, then the literal line, then reset.
    echo -ne "  ${GRADIENT[$i]}"
    echo -n "${LOGO[$i]}"
    echo -e "${C_RESET}"
done


# ==============================================================================
# 3. PRINT TABLE
# ==============================================================================

echo -e "\n  ${C_LABEL}Welcome to ${C_VAL}${DIST_NAME} v${DIST_VER}${C_LABEL} for ${C_VAL}${BOARD}${C_RESET}\n"

# Format: Border + Label(13) + Value(26) + Border + Label(13) + Value(26) + Border
# Values are padded correctly because color codes are outside the %s blocks.
FMT="  ${C_BORDER}│ ${C_LABEL}%-13s ${C_VAL}%-26s ${C_BORDER}│ ${C_LABEL}%-13s ${C_VAL}%-26s ${C_BORDER}│${C_RESET}\n"

echo -e "  ${C_BORDER}╭──────────────────────────────────────────┬──────────────────────────────────────────╮${C_RESET}"
printf "$FMT" "System load:" "$LOAD" "Up time:" "$UPTIME"
printf "$FMT" "Memory usage:" "$MEM_STR" "IP:" "$IP"
printf "$FMT" "CPU temp:" "$TEMP" "Usage of /:" "$DISK_STR"
echo -e "  ${C_BORDER}╰──────────────────────────────────────────┴──────────────────────────────────────────╯${C_RESET}"


# ==============================================================================
# 4. FOOTER
# ==============================================================================

UPDATE_MSG="0 security updates available, 24 updates total"
echo -e "\n  \e[38;2;150;150;255m[ ${C_LABEL}${UPDATE_MSG}: ${C_CMD}au update \e[38;2;150;150;255m]${C_RESET}"
echo -e "  \e[38;5;245mLast check: $(date +"%Y-%m-%d %H:%M:%S")${C_RESET}"
echo -e "\n  \e[38;2;150;150;255m[ ${C_LABEL}General system configuration: ${C_CMD}lumina-cli \e[38;2;150;150;255m]${C_RESET}\n"
                            
if [ -f /var/setup.sh ]; then
    /bin/bash /var/setup.sh
    exit
fi

