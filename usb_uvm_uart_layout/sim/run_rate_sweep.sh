#!/usr/bin/env bash
set -u
# The project must supply its supported clock values. The supplied CDR uses
# 480 MHz; the independent TX tick block can be characterized separately.
values=${CLK_HZ_VALUES:-480000000}
role=${USB_ROLE:-0}
simulator=${XRUN:-xrun}
if ! command -v "$simulator" >/dev/null 2>&1; then
  printf 'BLOCKED: %s unavailable\n' "$simulator" >&2
  exit 2
fi
failed=0
mkdir -p logs
for hz in $values; do
  if [[ ! "$hz" =~ ^[0-9]+$ || "$hz" == 0 ]]; then
    printf 'Invalid clock value: %s\n' "$hz" >&2
    failed=1
    continue
  fi
  if ! "$simulator" -64bit -sv -access +rwc -top usb_speed_tick_rate_tb \
      -defparam "usb_speed_tick_rate_tb.CLK_HZ=$hz" \
      -defparam "usb_speed_tick_rate_tb.ROLE=$role" \
      ../rtl/phy_top/pkg.sv ../rtl/phy_tx/bit_enable.sv usb_speed_tick_rate_tb.sv \
      -l "logs/tick_rate_${hz}_role${role}.log"; then
    failed=1
  fi
done
exit "$failed"
