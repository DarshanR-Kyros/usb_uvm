#!/usr/bin/env bash
# Continue through all applicable PHY cases even if a DUT failure occurs.
set -u
seed="${1:-1}"
mkdir -p logs
summary="logs/regression_seed${seed}.tsv"
printf 'Test\tSpeed\tFault\tReset\tResult\tLog\n' > "$summary"
passed=0
failed=0
while IFS=$'\t' read -r test speed fault reset; do
  [[ -z "$test" || "$test" == \#* ]] && continue
  log="logs/${test}_speed${speed}_fault${fault}_reset${reset}_seed${seed}.log"
  printf 'RUN %s speed=%s fault=%s reset=%s seed=%s\n' "$test" "$speed" "$fault" "$reset" "$seed"
  if make run TEST="$test" USB_SPEED="$speed" FAULT="$fault" RESET_CASE="$reset" SEED="$seed"; then
    rc=0
  else
    rc=$?
  fi
  if [[ $rc -eq 0 && -f "$log" ]] &&
     grep -Eq 'UVM_ERROR[[:space:]]*:[[:space:]]*0([[:space:]]|$)' "$log" &&
     grep -Eq 'UVM_FATAL[[:space:]]*:[[:space:]]*0([[:space:]]|$)' "$log"; then
    result=PASS
    passed=$((passed+1))
  else
    result=FAIL
    failed=$((failed+1))
  fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$test" "$speed" "$fault" "$reset" "$result" "$log" >> "$summary"
  printf '%s: %s\n' "$result" "$log"
done < regression_cases.tsv
printf 'Regression summary: passed=%d failed=%d; details=%s\n' \
  "$passed" "$failed" "$summary"
[[ $failed -eq 0 && $passed -gt 0 ]]
