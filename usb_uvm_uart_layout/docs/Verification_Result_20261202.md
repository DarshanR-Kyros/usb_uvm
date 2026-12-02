# USB 2.0 PHY UVM update and execution status

## Architecture reviewed

`top_tb` instantiates `phy_top`, the PHY and bus interfaces, and integration SVA. The PHY agent supplies SIE bytes; the existing line peer in `serial_agent/usb_slave_model.sv` independently encodes RX packets and decodes TX pins. The TX wire checker compares every symbol, stuffing event, EOP and decoded byte. The RX scoreboard consumes independently published expected peer bytes and checks DataOut, markers and public error status. Coverage samples accepted TX, RX and status events. Tests and regression entries remain in the existing UART-derived layout.

The supplied `phy_top` connects a direct TX PISO and an LS/FS CDR to the RX controller and elastic buffer. It does not instantiate a TX FIFO. Its CDR is disabled at HS and no HS receive source is connected. Neither protocol PID/CRC/handshake logic nor electrical chirp, termination or suspend controls are top-level features.

## Changed files

| File | Change |
|---|---|
| `serial_agent/usb_slave_model.sv` | Added deterministic pre-SYNC phase and fractional source-rate offset to the existing peer packet sequence, plus a one-clock line-glitch peer sequence; TX wire oracle remains independent. |
| `rtl/usb_phy_if.sv`, `env/top_tb.sv` | Added read-only CDR state, enable and recovered-strobe observation wires; no DUT RTL was changed. |
| `env/usb_phy_coverage.sv` | Added speed × CDR state/strobe and stimulus phase/rate/jitter bins. |
| `test/usb_phy_cdr_plan_test.sv`, `test_pkg/usb_phy_tb_pkg.sv` | Added and registered an LS/FS directed CDR suite with scored packet recovery, state, clock-enable and cadence checks. |
| `test/usb_phy_plan_tx_patterns_test.sv` | Added walking-bit pairs and run-length patterns 0–8 to the existing independent TX wire check. |
| `test/usb_phy_alignment_test.sv` | Sweeps 1–6 RX dribble bits and checks packet/error deltas separately. |
| `test/usb_phy_line_state_test.sv` | Compares independently driven J/K at CDR sample strobes, verifies the registered SIE LineState handoff and requires the complete peer packet at LS/FS/HS. |
| `test/usb_phy_rx_reset_boundary_test.sv` | Tests external SE0 intervals around and above 2.5 µs; separately checks sampled-digital SE0 duration, top-level reset status latency, and clear on J. |
| `sim/regression_cases.tsv`, `sim/README.md` | Registered both new CDR runs and documented command and scope. |
| `docs/USB_PHY_Current_Plan_Traceability.md` | Mapped all 52 supplied plan rows, including disambiguation of duplicate PHY/CDR IDs. |

The generator `generate_current_plan_trace.py` in the parent workspace reproduces the traceability file from the supplied plan and existing 40-row mapping; it is an analysis aid, not part of the simulator filelist.

## Build and run

Run these commands from `usb_uvm_uart_layout/sim` with Cadence Xcelium and its UVM support:

```sh
make compile
make run TEST=usb_phy_cdr_plan_test USB_SPEED=0 SEED=1
make run TEST=usb_phy_cdr_plan_test USB_SPEED=1 SEED=1
make run TEST=usb_phy_line_state_test USB_SPEED=0 SEED=1
make run TEST=usb_phy_line_state_test USB_SPEED=1 SEED=1
make run TEST=usb_phy_line_state_test USB_SPEED=2 SEED=1
make run TEST=usb_phy_rx_reset_boundary_test USB_SPEED=0 SEED=1
make run TEST=usb_phy_rx_reset_boundary_test USB_SPEED=1 SEED=1
make run TEST=usb_phy_plan_tx_patterns_test USB_SPEED=2 SEED=1
make run TEST=usb_phy_alignment_test USB_SPEED=1 SEED=1
make run TEST=usb_phy_fault_test USB_SPEED=1 FAULT=2 SEED=1
make run TEST=usb_phy_hs_rx_required_test USB_SPEED=2 SEED=1
make regression SEED=1
```

The regression currently lists 67 configurations. Its shell runner saves a TSV summary in `sim/logs/regression_seed1.tsv`, and each run has a separate log. The HS RX required case must remain a failure until a real HS receive source is implemented.

## Evidence and outcome

| Category | Result |
|---|---|
| Source registration | Static check passed: all 52 plan rows mapped; 67 configurations refer to defined test classes; all test files are included by the UVM package. |
| Script/commands | `bash -n sim/run_regression.sh` and `make -n -C sim compile` succeeded. Fractional ±500 ppm over 64 bytes was checked to produce nonzero one-clock corrections. |
| UVM compile/elaboration | Not executed: no Xcelium, VCS, Questa, Verilator, Icarus or SystemVerilog/UVM parser was found in this workspace. |
| UVM simulation/regression | Not executed. No new test is marked Passed. No actual RTL counterexample or mismatch log can be reported. |
| RTL failures | None observed here because no simulation ran. The missing HS RX integration is a source-level limitation; the dedicated required test is designed to fail with expected-vs-actual packet counts when run. |
| Testbench compile/model issues | No compiler result available. Static checks passed, but timing and driver scheduling still need simulator validation. |

## Coverage and design questions

The matrix marks partial rows rather than claiming every subscenario. A true sign-off needs runs, coverage database review, and additional targeted expansion for each listed gap. The TX FIFO-specific requirements are impossible against the supplied direct-PISO RTL. External HS PHY/chirp, USB protocol PID/CRC/endpoint behavior, and analog electrical limits cannot be verified through this top's signals. Internal CDR probes aid integration debugging but do not replace an independent TED/NCO arithmetic oracle or analog timing compliance setup.

Clarify the public receive policy for malformed packets: whether bytes already released before SE1/stuff abort are retained, and whether a specific final byte is tagged EOP. The current fault tests check externally visible error flags and a subsequent clean packet without inventing a complete discard rule.
