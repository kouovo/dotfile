#!/usr/bin/env bash

export PATH="${I3_EWW_ROOT:-$HOME/.config/i3-eww}/scripts:$PATH"

# AMD exposes a direct busy percentage. Intel's i915 driver does not expose a
# readable percentage here, so use the time spent outside RC6 as an active-time
# estimate. It is inexpensive and works without intel_gpu_top/perf privileges.
amd_busy_file=""
for file in /sys/class/drm/card*/device/gpu_busy_percent; do
    if [[ -r "$file" ]]; then
        amd_busy_file="$file"
        break
    fi
done

intel_rc6_file=""
for file in \
    /sys/class/drm/card*/device/drm/card*/gt/gt*/rc6_residency_ms \
    /sys/class/drm/card*/device/drm/card*/power/rc6_residency_ms; do
    if [[ -r "$file" ]]; then
        intel_rc6_file="$file"
        break
    fi
done

update_amd() {
    local value
    value="$(<"$amd_busy_file")"
    [[ "$value" =~ ^[0-9]+([.][0-9]+)?$ ]] || value=0
    eww update gpu="$value"
}

previous_time_ns=""
previous_idle_ms=""
update_intel() {
    local now_ns idle_ms elapsed_ms idle_delta value
    now_ns="$(date +%s%N)"
    idle_ms="$(<"$intel_rc6_file")"

    if [[ "$now_ns" =~ ^[0-9]+$ && "$idle_ms" =~ ^[0-9]+$ \
        && -n "$previous_time_ns" && -n "$previous_idle_ms" \
        && "$now_ns" -gt "$previous_time_ns" \
        && "$idle_ms" -ge "$previous_idle_ms" ]]; then
        elapsed_ms=$(( (now_ns - previous_time_ns) / 1000000 ))
        idle_delta=$((idle_ms - previous_idle_ms))
        value="$(awk -v elapsed="$elapsed_ms" -v idle="$idle_delta" '
            BEGIN {
                if (elapsed <= 0) {
                    busy = 0
                } else {
                    busy = 100 - idle * 100 / elapsed
                }
                if (busy < 0) busy = 0
                if (busy > 100) busy = 100
                printf "%.1f", busy
            }')"
    else
        value=0
    fi

    previous_time_ns="$now_ns"
    previous_idle_ms="$idle_ms"
    eww update gpu="$value"
}

update() {
    if [[ -n "$amd_busy_file" ]]; then
        update_amd
    elif [[ -n "$intel_rc6_file" ]]; then
        update_intel
    else
        # Keep the widget numeric when the GPU driver exposes no metric.
        eww update gpu=0
    fi
}

while true; do
    update
    sleep 5
done
