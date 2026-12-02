# Run with Xcelium

Requires Cadence Xcelium `xrun` with SystemVerilog and UVM 1.2 compatible support and covergroups. From `sim/`:

```sh
make compile
make run TEST=usb_phy_full_path_test USB_SPEED=1
make run TEST=usb_phy_full_path_test USB_SPEED=2
make run TEST=usb_phy_hs_peer_test USB_SPEED=2
make run TEST=usb_phy_peer_replay_test USB_SPEED=1
make run TEST=usb_phy_random_path_test USB_SPEED=0 SEED=11
make run TEST=usb_phy_fault_test USB_SPEED=0 FAULT=2
make run TEST=usb_phy_fault_test USB_SPEED=1 FAULT=2
make run TEST=usb_phy_reset_test USB_SPEED=1 RESET_CASE=2
make run TEST=usb_phy_plan_tx_patterns_test USB_SPEED=0 SEED=1
make run TEST=usb_phy_rx_sync_limits_test USB_SPEED=1 SEED=1
make run TEST=usb_phy_cdr_plan_test USB_SPEED=0 SEED=1
make run TEST=usb_phy_cdr_plan_test USB_SPEED=1 SEED=1
make run TEST=usb_phy_line_state_test USB_SPEED=0 SEED=1
make run TEST=usb_phy_line_state_test USB_SPEED=1 SEED=1
make run TEST=usb_phy_line_state_test USB_SPEED=2 SEED=1
make run TEST=usb_phy_rx_reset_boundary_test USB_SPEED=0 SEED=1
make run TEST=usb_phy_rx_reset_boundary_test USB_SPEED=1 SEED=1
make run TEST=usb_phy_hs_rx_required_test USB_SPEED=2 SEED=1
make regression SEED=1
```

`USB_SPEED=0/1/2` selects LS/FS/HS. The peer generates and independently scores clean HS RX packets by default. The supplied CDR cannot produce HS RX bytes, so `usb_phy_hs_rx_required_test` is expected to report a **real RTL/integration failure** until the receive path is implemented. `usb_phy_line_state_test` also requires the HS line states to reach the SIE. `usb_phy_hs_peer_test` checks peer HS signaling and DUT TX but does not require RxValid. Do not waive HS RX failures. `FAULT=1/2/3/4` chooses SE1/missing stuff/long SE0/broken SYNC for LS/FS RX. `RESET_CASE=0/1/2` selects initialization/during TX/during RX; RX reset is LS/FS only. `make regression` runs the 67 configurations in `regression_cases.tsv`, continues after failures and writes `logs/regression_seed1.tsv` plus an individual `logs/*.log` per run. It exits nonzero if any run fails. Check UVM_ERROR/UVM_FATAL totals, packet/byte counts and actual coverage before marking a result Passed. `make -n regression` prints the runner command; `cat regression_cases.tsv` lists every run. See `../docs/USB_PHY_Current_Plan_Traceability.md` for current test-plan IDs, limits and status.

The line-state test sends an independently encoded packet at LS/FS/HS,
checks external J/K against recovered pins only on CDR sample strobes, and
checks the subsequent SIE `LineState` register update. It also checks the
expected RX bytes. Static line levels with no CDR sample are outside the
recovered-output validity contract. The reset-boundary test drives 1199, 1200 and 1600
external SE0 clocks at LS/FS; its independent checker measures continuous
SE0 at the sampled CDR boundary and requires a correctly delayed top-level
`rx_bus_reset` rise/fall. An external 1200-clock SE0 interval need not contain
1200 sampled digital SE0 clocks because the CDR samples at bit centers.

The CDR plan test drives nominal, stuffed, alternating and 64-byte LS/FS
packets, quarter/half-bit initial phase offsets, fractional ±500 ppm source
rate, alternating ±1-clock jitter, idle glitch, SE1 disturbance with recovery,
and idle FS↔LS changes. The independent peer publishes expected RX bytes;
the scoreboard checks bytes and packet tags. Read-only probes expose CDR FSM
state, clock enable and recovered bit strobe for cadence and transition checks.
These functional checks do not establish the complete USB analog jitter or
frequency-tolerance mask, nor do they replace a block-level TED/NCO oracle.

For `FAULT=2`, the peer now sends `2D 00 55 00 FF FF 2D`, omitting required stuffed zeros. The first four bytes contain no stuffing trigger and are checked against `DataOut` by `FAULT_PREFIX` messages. The run of ones in the first `FF` then triggers the top-level `rx_stuff_err` check; the normal full-packet comparison is disabled because the controller aborts before the remaining bytes. The bit unstuffer's internal `stuff_err` can remain low when the controller detects and aborts the violating run first.

The filelist references the included RTL by relative path. Do not mix these files with another version of the same modules; substitute your production RTL in `filelist.f` if needed. Keep WIDTH=8 and 480 MHz defaults unless the TB parameters and timing functions are updated together.

`usb_phy_top_assertions.sv` is instantiated from `top_tb` and runs in every
simulation. The LS/FS replay test uses observed DUT TX bytes as stimulus for a
new external peer packet; the top-level local-TX receiver is squelched, so
this is not simultaneous DUT self-loopback. See `../VERIFICATION_AUDIT.md`
for implementation traceability and explicit sign-off exclusions. SimVision
waveforms: SIE valid/ready/data/SOP/EOP; `dut.dut_tx.bit_tick`, PISO,
stuff and NRZI internals; `bus_if.bus_dp/bus_dm/device_oe/phy_tx_valid`;
`dut.dut_cdr.recovered_bit_clk`, `dut.dut_rx.sop_det/eop_det`, RxActive,
RxValid, DataOut, RxError and debug statuses. Use `xrun -access +rwc` as in
the Makefile and inspect assertion messages as well as UVM reports.
