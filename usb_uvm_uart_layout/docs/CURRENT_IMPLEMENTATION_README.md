# USB PHY testbench update

This package extends the provided UVM environment. It includes the supplied RTL and the current test plan traceability in CURRENT_TESTPLAN_TRACE.md. Package and file-list ordering remain in test_pkg/usb_phy_tb_pkg.sv and sim/filelist.f.

The SIE driver publishes a precommitted source byte before presenting it. The scoreboard compares it with the PHY monitor's SIE-accepted data and tags. The peer wire checker subsequently compares the accepted packet with the digital TX pins. The peer generates RX line symbols and publishes the source bytes for RX comparison. The scoreboard flags unexpected alignment indications unless the test explicitly expects one.

The common random path chooses all three speeds and expects HS receive data. The supplied RTL CDR disables itself when speed is HS. That is a source-code observation. A simulator is required to establish the actual test result. No HS expected output is disabled because of that RTL.

In sim, use Xcelium with UVM support.

    make compile
    make run TEST=usb_phy_rx_directed_test USB_SPEED=1 SEED=1
    make run TEST=usb_phy_rx_directed_test USB_SPEED=2 SEED=1
    make run TEST=usb_phy_random_path_test RANDOM_PACKETS=500 SEED=1
    make phase_sweep SEED=1
    make buffer_sweep SEED=1
    make regression SEED=1

The random packet count is per speed. Regression logs are in sim/logs. Existing scripts test UVM_ERROR and UVM_FATAL summaries. SVA failures and simulator return codes also require review. The included compile_attempt_current.log records the unavailable simulator.

USB 2.0 section 7.1.7.5 specifies that an LS/FS device may treat SE0 longer than 2.5 microseconds as reset. The testbench's exact threshold and timing checks follow the RTL architecture's 2500 ns setting. The USB wording does not alone require that exact detection boundary. This assumption must be confirmed against the architecture.

The new time-based HS BFM can generate sub-clock offsets and rate and edge variations. Its behavior remains uncompiled and unexecuted. The current top exposes no chirp, suspend/resume control, termination select, or test-mode command. Their system-level tests require an appropriate interface and contract. Analog voltage, impedance, eye, and other electrical compliance require an analog model or lab measurements.

Unresolved implementation gaps and dependencies are listed per plan ID in the traceability report. No test is claimed to have passed, and no code coverage or functional coverage closure is claimed.

## Additional 2026-12-03 changes

- usb_phy_tx_sie_lengths_test checks packet lengths 1, 2, 3, 16 and 64 through the independent source, accepted-byte and wire checkers.
- usb_phy_rx_line_positions_test injects SE1 at every byte boundary in a four-byte packet, compares any delivered bytes against the permissible pre-error prefix, checks top-level error events and tests clean recovery. The test crosses speed and injection position.
- usb_phy_cdr_random_timing_test randomizes speed per packet and LS/FS source timing. HS reception is required with random sub-clock phase, rate, and edge variations.
- RESET_CASE=6, 7 and 8 interrupt RX SYNC, data and EOP. The peer drops the remaining symbols after an interrupted packet. Reset phase coverage crosses the selected reset case and speed.
- All changes remain uncompiled and unexecuted. Assertions about exact pre-error prefix and diagnostic timing require architecture review.

Example commands

    make run TEST=usb_phy_tx_sie_lengths_test USB_SPEED=0 SEED=1
    make run TEST=usb_phy_rx_line_positions_test USB_SPEED=2 SEED=1
    make run TEST=usb_phy_cdr_random_timing_test USB_SPEED=1 SEED=1
    make run TEST=usb_phy_reset_test USB_SPEED=1 RESET_CASE=8 SEED=1

The regression runner reports BLOCKED_SIMULATOR when the configured xrun executable is unavailable. Build or elaboration diagnostics are reported separately from run-time failures. The runner was checked with synthetic clean and UVM-error log fixtures. Those checks did not compile or simulate SystemVerilog.


## Latest changes

usb_phy_elastic_random_stress_test randomizes speed, packet length, data and SIE-enable release phase with a no-overflow oracle. usb_phy_hs_timing_edges_test generates 18 HS timing combinations with a femtosecond-resolution peer. HS expected RX bytes and EOP remain enabled. The timing values are stimulus settings requiring simulator validation and assessment against the applicable USB compliance limits.

    make run TEST=usb_phy_elastic_random_stress_test USB_SPEED=1 SEED=1
    make run TEST=usb_phy_hs_timing_edges_test USB_SPEED=2 SEED=1

The test plan is still partially implemented. SIE contract negative tests, complete randomized recovery checking, elastic-buffer token/occupancy checks, and some timing requirements remain open. The updated source has not been compiled or simulated.

## Five requested areas update

- Random fault traffic checks the delivered malformed-packet prefix before sending a scored recovery packet.
- usb_phy_eb_checker probes elastic-buffer ingress, token ordering, occupancy, read enable, prefill, and pointer-wrap coverage. It is tied to the supplied u_eb hierarchy and requires adaptation if that hierarchy changes.
- usb_phy_eb_overflow_line_error_test exercises combined overflow and line error at LS, FS, and HS, followed by clean recovery.
- usb_phy_mixed_path_random_test selects speed and TX, RX, injected line fault, or reset recovery. Its speed/action cross records the selected operations.
- HS sub-clock stimulus remains available through usb_phy_hs_timing_edges_test.

The complete SIE contract-violation suite, some packet-error outcomes and timing/turnaround bounds remain open. The elastic checker and all new tests have not been compiled or simulated. See CURRENT_TESTPLAN_TRACE.md for per-plan details.

## Latest five-area changes

The mixed random test now includes reset during TX and during peer RX. The SIE assertion monitor checks unknown valid/data/tags, SOP on the first accepted byte, and a repeated SOP before EOP. TX latency limits can be supplied through EXTRA_ARGS with +TX_SYNC_LATENCY_MIN, +TX_SYNC_LATENCY_MAX, +TX_EOP_LATENCY_MIN and +TX_EOP_LATENCY_MAX. Bounds must come from the design contract.

The dedicated negative stimulus and expected-failure handling for all SIE violations remain incomplete. Other packet-error and timing combinations remain open. These additions remain uncompiled and unexecuted.

## SIE source contract negative test

`usb_phy_sie_violation_test` deliberately drives the DUT SIE interface with valid dropped under backpressure, changes to data/SOP/EOP/SOF under backpressure, unknown data, unknown valid, a missing SOP, valid held after EOP without a new SOP, and a second SOP before EOP. A report catcher accepts only the specific expected SIE report ID for each injection and the exact associated wire-monitor stability report. It checks that each expected report occurred and runs a legal TX recovery packet. Missing EOP and underrun recovery are covered by `usb_phy_underrun_test`.

These are violations by the test source. The supplied RTL does not specify a general DUT response to each invalid SIE input, so the test checks the source contract and subsequent recovery. A simulation trace of valid and ready cannot establish whether valid depends combinationally on ready for all possible values; a structural check or independent control of ready is needed for that requirement.

    make run TEST=usb_phy_sie_violation_test USB_SPEED=0 SEED=1
    make run TEST=usb_phy_sie_violation_test USB_SPEED=1 SEED=1
    make run TEST=usb_phy_sie_violation_test USB_SPEED=2 SEED=1
    make run TEST=usb_phy_underrun_test USB_SPEED=1 SEED=1

The SIE assertion reporting and negative tests have not been compiled or simulated.


## Latest source additions

usb_phy_bidirectional_turnaround_test drives both ownership directions with three requested gap values at each speed. The wire checker and RX scoreboard check the transferred packets. USB turnaround compliance bounds and the ownership of enforcing them still need an architecture contract.

usb_phy_elastic_boundary_test fills to the last data slot and repeats fill/drain cycles. The buffer sweep includes this test and the simultaneous overflow/line-error test.

make fault_matrix drives the existing random fault/recovery sequence with selected speeds, fault kinds and positions. Fault coverage crosses speed, kind, position, detection and recovery. HS stuff violation before the first complete byte lacks a byte-qualified EOP observation on this top; that specific case is reported as an observability limitation. Stuck-line and partial-byte expected outcomes require design-contract review.

No compile or simulation was performed for this update.

See THREE_AREA_IMPLEMENTATION.md for the latest SIE dependency, malformed RX and elastic-buffer work.


## Rate sweep and blocked requirements

The independent TX tick-rate check uses USB 2.0 section 7.1.11 and a configurable device role. Supply the project-supported clock values explicitly:

    make rate_sweep CLK_HZ_VALUES="480000000 480001000" USB_ROLE=0

ROLE=0 selects host/hub/high-speed-capable tolerances; ROLE=1 selects full-speed-only; ROLE=2 selects low-speed-only. This checks the TX tick block, while the supplied integrated CDR assumes 480 MHz. A listed clock is a test input, not a declaration that the project supports it.

The bidirectional turnaround test checks requested TX-to-peer gaps measured on bus ownership signals and checks packets in both directions. The exact architecture timing limits and all earliest-gap/phase combinations still require the design contract. sim/blocked_plan_cases.tsv lists absent system-level interfaces and the missing SIE source. Full regression records these as BLOCKED_INTERFACE and returns a nonzero result when blockers remain.

No SystemVerilog build or simulation was executed.

Use LATEST_STATUS.md as the current summary when older sections differ.
