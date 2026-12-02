#!/usr/bin/env bash
set -u
simulator=${XRUN:-xrun}
if ! command -v "$simulator" >/dev/null 2>&1; then
  printf 'BLOCKED: simulator %s is unavailable\n' "$simulator" >&2
  exit 2
fi
failed=0
run() {
  local test=$1 speed=$2 phase=$3 depth=$4 prefill=$5
  local dir="logs/sweep_$speed-$phase-$depth-$prefill"
  local seed=${SEED:-1}
  local log="$dir/${test}_speed${speed}_fault1_reset0_seed${seed}.log"
  rm -f "$log"
  if ! make run TEST="$test" USB_SPEED="$speed" SIE_PHASE="$phase" EB_DEPTH="$depth" EB_PREFILL="$prefill" LOG_DIR="$dir" FAULT=1 RESET_CASE=0 SEED="$seed" ||
     ! grep -Eq 'UVM_ERROR +: +0([[:space:]]|$)' "$log" ||
     ! grep -Eq 'UVM_FATAL +: +0([[:space:]]|$)' "$log"; then failed=1; fi
}
for speed in 0 1 2; do
  case "$1" in
    phase) for phase in {0..7}; do
      for test in usb_phy_tx_latency_phase_test usb_phy_bidirectional_turnaround_test; do
        run "$test" "$speed" "$phase" 16 2
      done
    done ;;
    buffer) for depth in 8 16 32; do for prefill in 1 2 3; do
      for test in usb_phy_elastic_buffer_test usb_phy_elastic_boundary_test usb_phy_elastic_overflow_test usb_phy_eb_overflow_line_error_test usb_phy_eb_overflow_align_error_test usb_phy_eb_overflow_stuff_error_test; do
        run "$test" "$speed" 0 "$depth" "$prefill"
      done
    done; done ;;
    *) exit 2 ;;
  esac
done
exit "$failed"
