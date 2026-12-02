# USB PHY test-plan traceability

Source: USB_2_0_Digital_PHY_Final_testPlan(2).xlsx. For the latest HS CDR integration and superseding interface notes, see LATEST_RTL_INTEGRATION.md. This mapping has not been revalidated by simulation.

Plan rows are reported as partial or blocked. Existing functional covergroups cover selected TX/RX length, speed, status, CDR and line states; they do not constitute coverage closure for these rows.

## PHY-01 — usb_phy_reset_clock_mode_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RESET_CLK_MODE.
- Planned stimulus: Run power-on reset at LS,FS,HS; reset during TX SYNC, data, trailing stuff and EOP; reset during RX lock, data and EOP and while EB has queued tokens; check DIV=8 SIE enable, legal idle-speed changes and reserved speed->FS. Run the applicable scenarios at LS (0), FS (1), and HS (2), using speed-specific timing and signaling.
- Planned checks: Assert clean idle pad/tx_valid and known RX status; no stale data/flags/tokens; one SIE update per enable; next packet passes independently at each speed. Compare actual and expected results at each speed; missing required receive data is a failure.
- Mapped tests/sequences: usb_phy_reset_test, usb_phy_speed_switch_test. RESET_CASE=6,7,8 target RX SYNC, data, EOP respectively.
- Implementation review: Partial: existing testcase covers some scenarios; audit against the row is still required.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_speed_switch_test USB_SPEED=1 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-02 — usb_phy_tx_sie_protocol_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TX_PISO_READY.
- Planned stimulus: For LS,FS,HS run 1,2,3,16,64 byte transfers; vary SOP/EOP positions, valid stalls, ready-before-enable phase, continuous 60 MHz HS supply, unexpected SOP and non-SOP idle head, no-next-byte underrun. Run the applicable scenarios at LS (0), FS (1), and HS (2), using speed-specific timing and signaling.
- Planned checks: Score accepted byte/order exactly once at SIE edge; ready stretched without double-pop; LSB-first output; stale head discarded; underrun cleanly terminates and internal tx_underrun pulses; next packet works. Compare actual and expected results at each speed; missing required receive data is a failure.
- Mapped tests/sequences: usb_phy_tx_test, usb_phy_underrun_test, usb_phy_tx_sie_lengths_test.
- Implementation review: Partial: existing testcase covers some scenarios; audit against the row is still required.
- Coverage currently available: cg_tx (speed, packet length). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_tx_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-03 — usb_phy_tx_encoding_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TX_SYNC_NRZI_STUFF.
- Planned stimulus: For each speed send 00,FF,55,AA, walking 0/1, random and long runs; exercise 0..6 ones, SYNC/data seam, cross-byte stuffing, sixth one on last data bit, repeated dense stuffing and both NRZI terminal polarities. Run the applicable scenarios at LS (0), FS (1), and HS (2), using speed-specific timing and signaling.
- Planned checks: Independent wire oracle checks LS/FS 8 and HS 32 SYNC symbols, J/K maps, bit period 320/40/1 clocks, NRZI zero toggle/one hold, one stuffed zero after six ones including at packet end, no gaps or extra data. Compare actual and expected results at each speed; missing required receive data is a failure.
- Mapped tests/sequences: usb_phy_tx_corner_test, usb_phy_plan_tx_patterns_test.
- Implementation review: Partial: existing testcase covers some scenarios; audit against the row is still required.
- Coverage currently available: cg_tx (speed, packet length). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_tx_corner_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-04 — usb_phy_tx_eop_packet_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TX_EOP_SOF.
- Planned stimulus: Each speed: single/multibyte, contiguous and back-to-back packets, final stuffed zero, pads release; HS with sof_packet=0/1 and final J/K; set sof_packet at LS/FS to confirm isolation. Run the applicable scenarios at LS (0), FS (1), and HS (2), using speed-specific timing and signaling.
- Planned checks: Independent oracle checks data-to-EOP adjacency; LS/FS SE0 x2 then proper J; HS unstuffed 8 or SOF 40 opposite-polarity symbols; exactly one EOP/packet; return to correct idle with tx_valid=0. Compare actual and expected results at each speed; missing required receive data is a failure.
- Mapped tests/sequences: usb_phy_tx_corner_test, usb_phy_full_path_test.
- Implementation review: Partial: existing testcase covers some scenarios; audit against the row is still required.
- Coverage currently available: cg_tx (speed, packet length). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_tx_corner_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-05 — usb_phy_cdr_lock_recovery_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: CDR_ACQUIRE.
- Planned stimulus: At LS/FS vary asynchronous input phase; feed compatible analog_serial and D+/D-; pulse enable and reset; sweep idle/J, SE0, SE1, interpacket gaps and short input glitches/chatter; reacquire subsequent packet. Verify recovered bit-clock frequency and sampling cadence at FS and LS speeds; check correct clock generation, mid-bit sampling position, data alignment and absence of missing or duplicate sampling events during packet reception and reacquisition.
- Planned checks: Check 2FF/deglitch threshold, FS 1:1 and LS 1:8 CE, OS=40, mid-bit sample strobe, lock acquisition/loss/relock and exactly matching received packet without spurious bytes. Check recovered_bit_clk timing against the selected USB speed; verify FS and LS sampling cadence, stable recovered clock during tracking, correct data sampling alignment and proper clock recovery after reset, enable interruption and loss of lock.
- Mapped tests/sequences: usb_phy_cdr_plan_test, usb_phy_cdr_random_timing_test, usb_phy_hs_timing_edges_test.
- Implementation review: The common CDR test now sends and requires HS receive data and recovered strobes. Detailed HS CDR acquisition-state behavior requires the HS architecture contract.
- Coverage currently available: cg_cdr_state, cg_cdr_stim (selected CDR states and stimulus). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_cdr_plan_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-06 — usb_phy_cdr_timing_stress_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: CDR_TED_LOOP.
- Planned stimulus: Across all speeds vary source phase, supported frequency offsets and jitter, early/late transitions, timeout and recovery; inject out-of-range timing as negative characterization.
- Planned checks: Verify compliant packets, sampling windows, CDR stability and loss/recovery using the speed-specific CDR architecture and USB limits.
- Mapped tests/sequences: usb_phy_cdr_plan_test, usb_phy_cdr_random_timing_test, usb_phy_hs_timing_edges_test.
- Implementation review: Partial: existing testcase covers some scenarios; audit against the row is still required.
- Coverage currently available: cg_cdr_state, cg_cdr_stim (selected CDR states and stimulus). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_cdr_plan_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-07 — usb_phy_rx_valid_packet_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_DATA_FRAME.
- Planned stimulus: At every speed send valid 0,1,2,3,16,64-byte packets, diverse bit patterns and stuffing boundaries; vary packet gaps and first/last bytes.
- Planned checks: Compare every expected DataOut byte, ordering, RxValid, RxActive, SOP/EOP, status and line state with an independent speed-specific model; zero-byte behavior follows interface contract.
- Mapped tests/sequences: usb_phy_rx_directed_test, usb_phy_slave_rx_test.
- Implementation review: Directed frame lengths 0 (SYNC/EOP robustness), 1,2,3,16,64 with byte and marker checks.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_slave_rx_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-08 — usb_phy_rx_sync_guard_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_SYNC.
- Planned stimulus: At all speeds inject nominal, minimum supported, truncated and malformed SYNC; test SYNC-like data and post-abort tail followed by a clean packet.
- Planned checks: Check valid SYNC acceptance and single SOP, reject malformed starts, check qualified rx_sync_err and drain/rearm; compare next clean packet.
- Mapped tests/sequences: usb_phy_rx_sync_limits_test.
- Implementation review: Partial: existing testcase covers some scenarios; audit against the row is still required.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_rx_sync_limits_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-09 — usb_phy_rx_eop_line_fault_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_EOP_LINE.
- Planned stimulus: At each speed inject applicable normal and malformed EOP, SE1 during packet, stuck symbols and missing EOP; send remaining tail and a clean packet.
- Planned checks: Check speed-specific EOP detection, error status, abort and drain, no ghost packet and clean recovery.
- Mapped tests/sequences: usb_phy_rx_error_corner_test, usb_phy_fault_test, usb_phy_random_fault_recovery_test, usb_phy_rx_line_positions_test.
- Implementation review: Partial: existing testcase covers some scenarios; audit against the row is still required.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_rx_error_corner_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-10 — usb_phy_rx_stuff_align_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_STUFF_ALIGN.
- Planned stimulus: At all speeds send legal stuffing around SYNC, byte and packet boundaries; inject malformed bit streams, partial bytes and applicable EOP dribble followed by clean packets.
- Planned checks: Check byte output, stuffing removal, speed-specific EOP interpretation, alignment/status policy, packet validity and recovery.
- Mapped tests/sequences: usb_phy_fault_test, usb_phy_alignment_test.
- Implementation review: Partial final byte 1..7, LS/FS dribble and separate HS post-EOP dribble. Architecture-specific alignment expectation requires execution.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_fault_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-11 — usb_phy_rx_bus_reset_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_BUS_RESET.
- Planned stimulus: At all speeds exercise applicable reset, idle and interruption sequences, including LS/FS SE0 thresholds and HS idle; test recovery after each case.
- Planned checks: Check LS/FS rx_bus_reset threshold and clear; HS idle alone must not assert the LS/FS reset flag; check any HS reset flow only through supported control.
- Mapped tests/sequences: usb_phy_rx_reset_boundary_test.
- Implementation review: Partial: existing testcase covers some scenarios; audit against the row is still required.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_rx_reset_boundary_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-12 — usb_phy_rx_elastic_flow_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_EB_FLOW.
- Planned stimulus: LS/FS packet sizes 0,1,2,3 and long; vary SIE-enable phase and burst gaps; inspect tokens T_START/DATA/END, PREFILL=2, final byte/status and repeated pointer wrap; sweep legal DEPTH/PREFILL. Run the applicable scenarios at LS (0), FS (1), and HS (2), using speed-specific timing and signaling.
- Planned checks: SIE outputs change only on sie_clk_en; start release with prefill or T_END, one token per enable; correct ordered bytes/tags; RxError/status at T_END while active; next enable clears RxActive; sync-error pulse stretched and LineState/reset sampled. Compare actual and expected results at each speed; missing required receive data is a failure.
- Mapped tests/sequences: usb_phy_elastic_buffer_test.
- Implementation review: Flow at 1,2,3,4 bytes; depth 8/16/32 and prefill 1/2/3 sweep. Read-only usb_phy_eb_checker checks ingress token, order, occupancy, read enable, prefill and pointer-wrap coverage. Simulation validation remains open.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_elastic_buffer_test USB_SPEED=2 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-13 — usb_phy_rx_elastic_overflow_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_EB_OVERFLOW.
- Planned stimulus: Hold SIE enables to fill EB to DEPTH-1, inject >DEPTH bytes, vary last-byte/end-token collision and pointer wrap; restore enable and send a clean packet; repeat with simultaneous RX error. Run the applicable scenarios at LS (0), FS (1), and HS (2), using speed-specific timing and signaling.
- Planned checks: Compare retained bytes in order, dropped byte count per reference; reserve T_END, RxError high at end; hierarchical rx_eb_overflow=1; no stale flags/tokens or failure of next packet. Compare actual and expected results at each speed; missing required receive data is a failure.
- Mapped tests/sequences: usb_phy_elastic_overflow_test, usb_phy_elastic_random_stress_test.
- Implementation review: Partial: existing testcase covers some scenarios; audit against the row is still required.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_elastic_overflow_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-14 — usb_phy_full_path_speed_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TOP_INTEGRATION.
- Planned stimulus: At LS, FS and HS alternate peer RX and DUT TX packets with bus turnaround, injected RX fault and recovery; change speed only after quiescence.
- Planned checks: Use independent TX wire and RX byte models at each speed; check ordering, timing, error isolation, recovery and no contention.
- Mapped tests/sequences: usb_phy_full_path_test.
- Implementation review: Common TX/RX path now drives HS and reports missing reception.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_full_path_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-16 — usb_phy_tx_random_traffic_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TX_RANDOM.
- Planned stimulus: For each speed generate at least 500 legal packets; vary 1..256 bytes, payload bias all-0/all-1/alternating/walking/random, stuffed-run positions, SOF hint in HS, initial SIE phase, legal gaps and consecutive packets; precommit source bytes before observing DUT. Randomize usb_speed independently per packet across LS, FS and HS; change speed only after TX and RX are quiescent, enforce speed-specific timing and run fixed-seed replay. Run the applicable scenarios at LS (0), FS (1), and HS (2), using speed-specific timing and signaling.
- Planned checks: Decode actual dp/dm independently and compare every accepted byte, SYNC, NRZI, stuffing, EOP, idle, byte order and acceptance count; cross speed×length×pattern×stuff boundary×SOF; no vacuous no-packet pass. Cover each speed and each applicable speed transition; report missing expected received data as a failure. Compare actual and expected results at each speed; missing required receive data is a failure.
- Mapped tests/sequences: usb_phy_random_path_test.
- Implementation review: 500 TX and 500 RX packets per speed by default, shuffled speed order, lengths 1..256 and six payload families. Precommitted source bytes are compared against accepted SIE bytes; wire oracle compares accepted bytes against TX pins. These connections require simulation validation.
- Coverage currently available: cg_tx (speed, packet length). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_random_path_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-17 — usb_phy_rx_random_packet_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_RANDOM.
- Planned stimulus: Randomize LS, FS and HS independently for each packet; vary valid payload lengths, data patterns, legal stuffing, SYNC/EOP and phase; send at least 500 packets per speed.
- Planned checks: Compare exact packet contents, markers, status and timing window for each selected speed; missing HS output is a failure; cross speed, length, pattern and phase.
- Mapped tests/sequences: usb_phy_random_path_test, usb_phy_rx_directed_test.
- Implementation review: Same 500-per-speed schedule, legal shortened HS SYNC, randomized HS post-EOP dribble, LS/FS launch offset. HS fractional launch phase remains open.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_rx_directed_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-18 — usb_phy_rx_random_fault_recovery_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_FAULT_RANDOM.
- Planned stimulus: Randomize speed and inject applicable malformed SYNC, stuffing/EOP violations, SE1, missing EOP and partial bytes at varied positions; follow every injected fault with a clean packet.
- Planned checks: Check speed-specific error or EOP behavior, no ghost packet and clean recovery; cover speed, fault, position and length.
- Mapped tests/sequences: usb_phy_rx_error_corner_test, usb_phy_fault_test, usb_phy_random_fault_recovery_test, usb_phy_rx_line_positions_test.
- Implementation review: Random SE1, malformed SYNC, missing stuffed zero, stuck J/K with absent EOP, and partial final bytes; recovery data checked. Independent missing-EOP-only case and exhaustive position closure remain open.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_rx_error_corner_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-19 — usb_phy_cdr_random_timing_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: CDR_RANDOM.
- Planned stimulus: Randomize speed, compliant phase, clock offset, jitter, glitch and enable interruptions; separately characterize invalid timing at each speed.
- Planned checks: Check compliant packet recovery and CDR lock/loss using the correct speed-specific path; classify out-of-spec stimulus separately.
- Mapped tests/sequences: usb_phy_cdr_plan_test, usb_phy_cdr_random_timing_test, usb_phy_hs_timing_edges_test.
- Implementation review: Random LS/FS phase, rate, and jitter plus HS nominal reception added in usb_phy_cdr_random_timing_test. HS fractional timing now uses a newly added femtosecond-resolution peer waveform. It requires simulator verification and compliance-tolerance review.
- Coverage currently available: cg_cdr_state, cg_cdr_stim (selected CDR states and stimulus). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_cdr_plan_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-20 — usb_phy_elastic_random_stress_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: EB_RANDOM.
- Planned stimulus: Randomize LS, FS and HS packets, burst spacing, enable phase, EB fill/wrap and diagnostic read stalls; sweep valid buffer parameters.
- Planned checks: Compare ordering, prefill, output hold, packet-end status, overflow and recovery at every speed.
- Mapped tests/sequences: usb_phy_elastic_overflow_test, usb_phy_elastic_random_stress_test.
- Implementation review: Buffer parameter sweep and randomized speed, bounded length and SIE read stall are implemented. Directed last-slot fills, repeated fill/drain, and combined overflow/line-error cases have been added; actual token coverage and results require simulation.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_elastic_overflow_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-21 — usb_phy_mixed_path_random_regression_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: INTEGRATION_RANDOM.
- Planned stimulus: Randomize speed and TX/RX direction, packet contents, legal idle transitions, resets and error injection; run mixed traffic and clean recovery at all speeds.
- Planned checks: Use independent TX and RX models, check ownership, byte order, speed-specific timing and recovery; fail missing packets at any speed.
- Mapped tests/sequences: usb_phy_random_path_test.
- Implementation review: usb_phy_mixed_path_random_test selects speeds and TX, RX, line-fault recovery and idle-reset recovery. Reset during active random traffic and full fault matrix remain open.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_random_path_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-22 — usb_phy_hs_reset_chirp_gap_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: HS_NEGOTIATION_GAP.
- Planned stimulus: Exercise device FS attach to reset; required HS Chirp K, hub K/J response, successful and failed negotiation, FS fallback, HS idle reset detection, suspend/resume return. Assess LS, FS, and HS where required for the port role; retain explicit nonapplicable combinations and missing interface blockers.
- Planned checks: Expected USB 2.0 §7.1.7.5 sequences and state/termination changes; phy_top has only usb_speed input and no chirp/termination or port-role controls, so cannot stimulate/observe compliant handshake through this top.
- Mapped tests/sequences: No implementation through current phy_top.
- Implementation review: Blocked: required digital control/status interface or system component is not present in supplied phy_top.
- Coverage currently available: No dedicated covergroup implemented. Scenario-specific bins and coverage closure remain to be established.
- Implementation status: BLOCKED — required system controls or observations absent.
- Simulation result: not executed. Xcelium unavailable.

## PHY-23 — usb_phy_suspend_resume_gap_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: POWER_STATE_GAP.
- Planned stimulus: Exercise global/selective suspend, idle and keep-alive, LS/FS/HS resume from host and remote-wakeup capable device, resume ending, reset versus suspend HS distinction. Assess LS, FS, and HS where required for the port role; retain explicit nonapplicable combinations and missing interface blockers.
- Planned checks: Expected USB 2.0 §§7.1.7.6–7.1.7.7 state transitions and digital drive controls; no suspend/resume or remote-wakeup state/control at top, so packet idle alone cannot close requirement.
- Mapped tests/sequences: No implementation through current phy_top.
- Implementation review: Blocked: required digital control/status interface or system component is not present in supplied phy_top.
- Coverage currently available: No dedicated covergroup implemented. Scenario-specific bins and coverage closure remain to be established.
- Implementation status: BLOCKED — required system controls or observations absent.
- Simulation result: not executed. Xcelium unavailable.

## PHY-24 — usb_phy_port_detect_gap_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: PORT_STATE_GAP.
- Planned stimulus: Check LS/FS device speed indication, connect/disconnect qualification, FS/HS termination select, HS squelch/disconnect digital outcomes and hub/device direction arbitration. Assess LS, FS, and HS where required for the port role; retain explicit nonapplicable combinations and missing interface blockers.
- Planned checks: Need pull-up/termination selections, connect/disconnect and squelch comparators and role/port signals; none at phy_top; record interface extension and system verification owner.
- Mapped tests/sequences: No implementation through current phy_top.
- Implementation review: Blocked: required digital control/status interface or system component is not present in supplied phy_top.
- Coverage currently available: No dedicated covergroup implemented. Scenario-specific bins and coverage closure remain to be established.
- Implementation status: BLOCKED — required system controls or observations absent.
- Simulation result: not executed. Xcelium unavailable.

## PHY-25 — usb_phy_testmode_hub_gap_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TESTMODE_HUB_GAP.
- Planned stimulus: Check TEST_SE0_NAK, TEST_J, TEST_K, TEST_PACKET, hub TEST_FORCE_ENABLE, test-mode entry/exit, repeater SYNC truncation/dribble, LS keep-alive and host frame/microframe cadence where applicable. Assess LS, FS, and HS where required for the port role; retain explicit nonapplicable combinations and missing interface blockers.
- Planned checks: USB §7.1.20 plus §7.1.12/§7.1.14 expectations, role-dependent; current top lacks test-mode, hub-repeater, frame scheduler and NAK protocol control; pin-level RX can still test SYNC tolerance in PHY-08.
- Mapped tests/sequences: No implementation through current phy_top.
- Implementation review: Blocked: required digital control/status interface or system component is not present in supplied phy_top.
- Coverage currently available: No dedicated covergroup implemented. Scenario-specific bins and coverage closure remain to be established.
- Implementation status: BLOCKED — required system controls or observations absent.
- Simulation result: not executed. Xcelium unavailable.

## PHY-26 — usb_phy_rx_encoding_error_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_INJECT_ENCODING.
- Planned stimulus: For every speed inject applicable malformed SYNC, bit-run violations, partial bytes and permitted dribble at early, middle and late packet positions; follow with clean traffic.
- Planned checks: Check qualified sync, stuff, alignment and aggregate status according to speed-specific behavior; compare valid output and recovery.
- Mapped tests/sequences: usb_phy_fault_test, usb_phy_rx_sync_limits_test, usb_phy_alignment_test.
- Implementation review: HS EOP is a deliberate bit-stuff violation; existing FS/LS fault assertions cannot be applied unchanged.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_fault_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-27 — usb_phy_rx_line_reset_error_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_INJECT_LINE_RESET.
- Planned stimulus: At every speed inject SE1, stuck symbols, missing or malformed EOP and applicable reset/idle patterns; vary injection position, tail data and recovery packet.
- Planned checks: Check speed-specific line error, packet termination and drain; check bus-reset status where applicable and successful recovery.
- Mapped tests/sequences: usb_phy_fault_test, usb_phy_rx_error_corner_test.
- Implementation review: Partial: existing testcase covers some scenarios; audit against the row is still required.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_rx_error_corner_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-28 — usb_phy_rx_buffer_error_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: RX_INJECT_BUFFER.
- Planned stimulus: At every speed temporarily stall SIE enable to force EB overflow, vary occupancy and pointer wrap, resume and transmit a clean packet.
- Planned checks: Check retained byte order, RxError, hierarchical overflow cause, packet end and clean recovery for all speeds.
- Mapped tests/sequences: usb_phy_elastic_overflow_test, usb_phy_elastic_random_stress_test.
- Implementation review: Overflow test now drives and checks HS; its behavior requires simulation and HS RTL.
- Coverage currently available: cg_rx, cg_status, cg_line_state and cg_fault_position (selected speed, length, status, SE1 position, recovery). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_elastic_overflow_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-29 — usb_phy_tx_data_rate_clk_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TX_RATE_CLK.
- Planned stimulus: For LS,FS,HS and every supported CLK_HZ value (480 MHz default plus each project-legal value), send 3 packets per speed; measure each bit period on dp/dm, first SYNC edge to EOP end, and total duration of a maximum-length packet; include CLK_HZ values whose clocks-per-bit is not an integer.
- Planned checks: Bit period equals the integer clock count computed from CLK_HZ; derived bit time is within the USB data-signaling-rate tolerance (LS +/-1.5%, FS +/-0.25%, HS +/-500 ppm - verify against the spec table); CLK_HZ values that cannot meet tolerance are reported as unsupported, not passed; no accumulated drift across the longest packet.
- Mapped tests/sequences: usb_phy_tx_data_rate_clk_test.
- Implementation review: Three packet patterns and the wire duration oracle added; CLK_HZ sweep and USB tolerance measurement remain incomplete.
- Coverage currently available: cg_tx (speed, packet length). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_tx_data_rate_clk_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-30 — usb_phy_tx_line_integrity_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TX_LINE_INTEGRITY.
- Planned stimulus: For each speed run PHY-03/04 traffic with per-clock sampling of dp, dm and tx_valid at the first SYNC symbol, every J<->K transition, SYNC/data seam, last data to EOP, EOP to release and reset during TX; check HS idle and LS/FS idle levels.
- Planned checks: dp and dm change in the same clock (no transient SE0/SE1 on a J<->K change); SE1 never driven; HS packet uses only J/K; no X/Z while tx_valid; tx_valid rise coincides with first SYNC symbol and fall follows the last EOP symbol with no extra symbol; idle pad level correct per speed when released; no glitch in the clock after release.
- Mapped tests/sequences: usb_phy_tx_line_integrity_test.
- Implementation review: Directed patterns and per-clock TX wire stability checking added; reset-in-TX uses a separate test; simulation remains required.
- Coverage currently available: cg_tx (speed, packet length). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_tx_line_integrity_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-31 — usb_phy_tx_inter_packet_gap_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TX_IPG.
- Planned stimulus: At LS/FS/HS present the next SOP at the earliest possible clock, then at +1..+N bit times and across SIE-enable phases; repeat for DUT TX to DUT TX, DUT TX to peer RX and peer RX to DUT TX.
- Planned checks: Measure last EOP symbol end to next SYNC start (bit times) for every case; compare with the project PHY/SIE gap requirement and the USB inter-packet delay limits; assert the PHY never starts SYNC earlier than the agreed minimum if the PHY owns the gap, otherwise record that the SIE owns it.
- Mapped tests/sequences: usb_phy_tx_inter_packet_gap_test, usb_phy_slave_turnaround_test.
- Implementation review: DUT-to-DUT gap is measured; bidirectional turnaround uses three requested gaps. Minimum and latency limits require supplied architecture bounds; earliest-gap and full phase combinations remain open.
- Coverage currently available: cg_tx (speed, packet length). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_tx_inter_packet_gap_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-32 — usb_phy_tx_max_length_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TX_MAX_LEN.
- Planned stimulus: HS maximum packet (PID + 1024 data + CRC16, about 1027 bytes - verify), FS maximum (about 1026 bytes - verify), LS 8-byte data packets and 1-byte packets; payloads all-0xFF, repeating 0x7F, all-zero, alternating and random; continuous SIE supply at HS, slow supply at LS/FS.
- Planned checks: Every byte matches; stuffed-bit count and exact total bit count match the oracle; no underrun or drift; EOP at the correct position; return to idle with tx_valid=0.
- Mapped tests/sequences: usb_phy_tx_max_length_test.
- Implementation review: Added five long packets with FF, 7F, 00, alternating and random patterns at each speed. Protocol-valid PID/CRC remains a SIE concern; simulation required.
- Coverage currently available: cg_tx (speed, packet length). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_tx_max_length_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-33 — usb_phy_tx_sie_contract_violation_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TX_SIE_NEG.
- Planned stimulus: Deliberately break the SIE rule: drop sie_valid before sie_ready; change data/SOP/EOP while stalled; make sie_valid depend on sie_ready; omit SOP on the first byte; send two SOPs; never send EOP; hold sie_valid after EOP; drive X on sie_data.
- Planned checks: SVA a_sie_stall_stable fires on the violation; record the PHY response and compare with the architecture contract; no hang (watchdog); tx_valid falls within a bounded time so the bus is not left driven; next legal packet passes.
- Mapped tests/sequences: usb_phy_underrun_test.
- Implementation review: usb_phy_sie_violation_test adds ten source-contract violations and report matching; usb_phy_underrun_test covers missing EOP. Combinational valid/ready dependency requires structural checking. All cases remain uncompiled and unexecuted.
- Coverage currently available: cg_tx (speed, packet length). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
- Example command: `make run TEST=usb_phy_underrun_test USB_SPEED=0 FAULT=1 RESET_CASE=0 SEED=1`.

## PHY-34 — usb_phy_tx_latency_phase_test

- Applicable speed: LS/FS/HS where meaningful for the feature and interface.
- Plan feature: TX_LATENCY.
- Planned stimulus: For each speed sweep SIE-enable phase against bit_tick and PISO pop across all 8 clock phases of the 60 MHz period; measure SIE accept to first SYNC symbol, last accepted byte to EOP start, and EOP end to tx_valid fall; run HS continuous supply at every phase.
- Planned checks: Latency bounded and consistent with the architecture document at every phase; no missed or duplicated byte at any phase; HS stream passes at all 8 phases with zero underrun; report minimum and maximum latency per speed.
- Mapped tests/sequences: usb_phy_tx_latency_phase_test.
- Implementation review: Eight divider-enable offsets at three speeds; signed latency, event order and TX wire checks. Absolute latency acceptance bounds await the design timing contract.
- Coverage currently available: cg_tx (speed, packet length). Scenario-specific bins and coverage closure remain to be established.
- Implementation status: PARTIAL — source changes uncompiled and unexecuted.
- Simulation result: not executed. Xcelium unavailable.
