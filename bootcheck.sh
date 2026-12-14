#!/usr/bin/env bash
set -u

usage() {
    echo "Usage: $0 cold|warm [serial]"
    echo "  cold = run after pulling power"
    echo "  warm = run after adb reboot"
    exit 1
}

EXPECTED="${1:-}"
[[ "$EXPECTED" == "cold" || "$EXPECTED" == "warm" ]] || usage
SERIAL="${2:-}"

ADB=(adb)
[[ -n "$SERIAL" ]] && ADB+=(-s "$SERIAL")

adb_out() { "${ADB[@]}" shell "$@" 2>/dev/null | tr -d '\r'; }

getprop() {
    local v
    v="$(adb_out getprop "$1")"
    echo "${v:-(empty)}"
}

classify() {
    local value="${1,,}" prop="$2"
    if [[ "$value" == "(empty)" ]]; then
        [[ "$prop" == "persist.sys.boot.reason" ]] && echo cold || echo unknown
        return
    fi
    case "$value" in
        reboot) echo cold ;;
        cold*|hard*|power_on*|poweron*|pon*|shutdown*) echo cold ;;
        warm*|reboot,*|recovery*|bootloader*|watchdog*|kernel_panic*) echo warm ;;
        *) echo unknown ;;
    esac
}

csvq() { local s="${1//\"/\"\"}"; printf '"%s"' "$s"; }

echo "Waiting for device..."
"${ADB[@]}" wait-for-device
until [[ "$(adb_out getprop sys.boot_completed)" == "1" ]]; do sleep 1; done

MODEL="$(getprop ro.product.model)"
BOOT_COUNT="$(adb_out settings get global boot_count)"
[[ -z "$BOOT_COUNT" || "$BOOT_COUNT" == "null" ]] && BOOT_COUNT="n/a"
UPTIME="$(adb_out cat /proc/uptime | cut -d' ' -f1)"
UPTIME="${UPTIME:-n/a}"

CSV="$(cd "$(dirname "$0")" && pwd)/bootcheck_results.csv"
[[ -f "$CSV" ]] || echo "model,boot_count,uptime_s,expected,property,value,detected,result" > "$CSV"

LINE="-------------------------------------------------------------------------------"
echo "Device: $MODEL   boot_count: $BOOT_COUNT   uptime: ${UPTIME}s   expected: $EXPECTED"
echo "$LINE"

i=0
PASSES=()
for PROP in sys.boot.reason sys.boot.reason.last ro.boot.bootreason persist.sys.boot.reason; do
    i=$((i + 1))
    VAL="$(getprop "$PROP")"
    DET="$(classify "$VAL" "$PROP")"
    if [[ "$DET" == "unknown" ]]; then RES="N/A"
    elif [[ "$DET" == "$EXPECTED" ]]; then RES="PASS"; PASSES+=("$PROP")
    else RES="FAIL"
    fi
    printf '%d) %-24s -> %-20s [detected: %-7s] %s\n' "$i" "$PROP" "$VAL" "$DET" "$RES"
    echo "$(csvq "$MODEL"),$(csvq "$BOOT_COUNT"),$(csvq "$UPTIME"),$EXPECTED,$PROP,$(csvq "$VAL"),$DET,$RES" >> "$CSV"
done

echo "$LINE"
if (( ${#PASSES[@]} )); then
    echo "Correct on this device: ${PASSES[*]}"
else
    echo "No property reported a $EXPECTED boot correctly"
fi
echo "Results appended to $CSV"
