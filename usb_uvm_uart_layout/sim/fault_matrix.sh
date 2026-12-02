#!/usr/bin/env bash
set -u
simulator=${XRUN:-xrun}
if ! command -v "$simulator" >/dev/null 2>&1; then
  printf 'BLOCKED: simulator %s is unavailable\n' "$simulator" >&2
  exit 2
fi
failed=0
seed=${SEED:-1}
for speed in 0 1 2; do
  for kind in 0 1 2 3 4; do
    for position in 0 1 2; do
      # A byte-qualified EOP cannot mark a packet with no complete byte.
      if [[ "$speed" == 2 && "$kind" == 2 && "$position" == 0 ]]; then
        continue
      fi
      dir="logs/fault_${speed}_${kind}_${position}"
      args="+FORCE_FAULT_KIND=$kind +FORCE_FAULT_SPEED=$speed +FORCE_FAULT_POSITION=$position +FAULT_ITERATIONS=1"
      log="$dir/usb_phy_random_fault_recovery_test_speed${speed}_fault1_reset0_seed${seed}.log"
      rm -f "$log"
      if ! make run TEST=usb_phy_random_fault_recovery_test USB_SPEED="$speed" FAULT=1 RESET_CASE=0 SEED="$seed" FAULT_ITERATIONS=1 LOG_DIR="$dir" EXTRA_ARGS="$args" ||
         ! grep -Eq 'UVM_ERROR[[:space:]]*:[[:space:]]*0([[:space:]]|$)' "$log" ||
         ! grep -Eq 'UVM_FATAL[[:space:]]*:[[:space:]]*0([[:space:]]|$)' "$log"; then
        failed=1
      fi
    done
  done
done
# The byte-qualified marker cannot identify this early HS case. The dedicated
# test checks the read-only detector probe and subsequent clean recovery.
dir="logs/fault_2_early_stuff"
log="$dir/usb_phy_hs_early_stuff_eop_test_speed2_fault1_reset0_seed${seed}.log"
rm -f "$log"
if ! make run TEST=usb_phy_hs_early_stuff_eop_test USB_SPEED=2 FAULT=1 RESET_CASE=0 SEED="$seed" LOG_DIR="$dir" ||
   ! grep -Eq 'UVM_ERROR[[:space:]]*:[[:space:]]*0([[:space:]]|$)' "$log" ||
   ! grep -Eq 'UVM_FATAL[[:space:]]*:[[:space:]]*0([[:space:]]|$)' "$log"; then
  failed=1
fi
exit "$failed"
