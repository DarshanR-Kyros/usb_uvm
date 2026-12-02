# USB PHY implementation traceability

Source review only. No simulation pass recorded.

| Plan ID | Plan test | Existing implementation | Status and open checks |
|---|---|---|---|
| PHY-01 | usb_phy_reset_clock_mode_test | usb_phy_reset_test, usb_phy_speed_switch_test | Partial: existing testcase covers some scenarios; audit against the row is still required. |
| PHY-02 | usb_phy_tx_sie_protocol_test | usb_phy_tx_test, usb_phy_underrun_test | Partial: existing testcase covers some scenarios; audit against the row is still required. |
| PHY-03 | usb_phy_tx_encoding_test | usb_phy_tx_corner_test, usb_phy_plan_tx_patterns_test | Partial: existing testcase covers some scenarios; audit against the row is still required. |
| PHY-04 | usb_phy_tx_eop_packet_test | usb_phy_tx_corner_test, usb_phy_full_path_test | Partial: existing testcase covers some scenarios; audit against the row is still required. |
| PHY-05 | usb_phy_cdr_lock_recovery_test | usb_phy_cdr_plan_test | Existing CDR-directed tests are LS/FS only; HS CDR architecture unavailable. |
| PHY-06 | usb_phy_cdr_timing_stress_test | usb_phy_cdr_plan_test | Partial: existing testcase covers some scenarios; audit against the row is still required. |
| PHY-07 | usb_phy_rx_valid_packet_test | usb_phy_rx_directed_test, usb_phy_slave_rx_test | Directed frame lengths 0 (SYNC/EOP robustness), 1,2,3,16,64 with byte and marker checks. |
| PHY-08 | usb_phy_rx_sync_guard_test | usb_phy_rx_sync_limits_test | Partial: existing testcase covers some scenarios; audit against the row is still required. |
| PHY-09 | usb_phy_rx_eop_line_fault_test | usb_phy_rx_error_corner_test, usb_phy_fault_test, usb_phy_random_fault_recovery_test | Partial: existing testcase covers some scenarios; audit against the row is still required. |
| PHY-10 | usb_phy_rx_stuff_align_test | usb_phy_fault_test, usb_phy_alignment_test | Partial final byte 1..7, LS/FS dribble and separate HS post-EOP dribble. Architecture-specific alignment expectation requires execution. |
| PHY-11 | usb_phy_rx_bus_reset_test | usb_phy_rx_reset_boundary_test | Partial: existing testcase covers some scenarios; audit against the row is still required. |
| PHY-12 | usb_phy_rx_elastic_flow_test | usb_phy_elastic_buffer_test | Flow at 1,2,3,4 bytes; depth 8/16/32 and prefill 1/2/3 sweep. Internal token ordering/prefill timing still needs a dedicated checker. |
| PHY-13 | usb_phy_rx_elastic_overflow_test | usb_phy_elastic_overflow_test | Partial: existing testcase covers some scenarios; audit against the row is still required. |
| PHY-14 | usb_phy_full_path_speed_test | usb_phy_full_path_test | Common TX/RX path now drives HS and reports missing reception. |
| PHY-16 | usb_phy_tx_random_traffic_test | usb_phy_random_path_test | 500 TX and 500 RX packets per speed by default, shuffled speed order, lengths 1..256 and six payload families. Accepted-byte wire oracle; independent source-to-accept comparison still needed. |
| PHY-17 | usb_phy_rx_random_packet_test | usb_phy_random_path_test, usb_phy_rx_directed_test | Same 500-per-speed schedule, legal shortened HS SYNC, randomized HS post-EOP dribble, LS/FS launch offset. HS fractional launch phase remains open. |
| PHY-18 | usb_phy_rx_random_fault_recovery_test | usb_phy_rx_error_corner_test, usb_phy_fault_test, usb_phy_random_fault_recovery_test | Random SE1, malformed SYNC, missing stuffed zero, stuck J/K with absent EOP, and partial final bytes; recovery data checked. Independent missing-EOP-only case and exhaustive position closure remain open. |
| PHY-19 | usb_phy_cdr_random_timing_test | usb_phy_cdr_plan_test | Existing CDR tests are LS/FS and peer HS fractional timing cannot be represented by 480 MHz cycle durations. |
| PHY-20 | usb_phy_elastic_random_stress_test | usb_phy_elastic_overflow_test | Multi-configuration buffer sweep with randomized excess bytes. Full random speed/occupancy/stall cross remains open. |
| PHY-21 | usb_phy_mixed_path_random_regression_test | usb_phy_random_path_test | Speed randomization added; random reset and error injection not implemented. |
| PHY-22 | usb_phy_hs_reset_chirp_gap_test | No implementation through current phy_top | Blocked: required digital control/status interface or system component is not present in supplied phy_top. |
| PHY-23 | usb_phy_suspend_resume_gap_test | No implementation through current phy_top | Blocked: required digital control/status interface or system component is not present in supplied phy_top. |
| PHY-24 | usb_phy_port_detect_gap_test | No implementation through current phy_top | Blocked: required digital control/status interface or system component is not present in supplied phy_top. |
| PHY-25 | usb_phy_testmode_hub_gap_test | No implementation through current phy_top | Blocked: required digital control/status interface or system component is not present in supplied phy_top. |
| PHY-26 | usb_phy_rx_encoding_error_test | usb_phy_fault_test, usb_phy_rx_sync_limits_test, usb_phy_alignment_test | HS EOP is a deliberate bit-stuff violation; existing FS/LS fault assertions cannot be applied unchanged. |
| PHY-27 | usb_phy_rx_line_reset_error_test | usb_phy_fault_test, usb_phy_rx_error_corner_test | Partial: existing testcase covers some scenarios; audit against the row is still required. |
| PHY-28 | usb_phy_rx_buffer_error_test | usb_phy_elastic_overflow_test | Overflow test now drives and checks HS; its behavior requires simulation and HS RTL. |
| PHY-29 | usb_phy_tx_data_rate_clk_test | usb_phy_tx_data_rate_clk_test | Three packet patterns and the wire duration oracle added; CLK_HZ sweep and USB tolerance measurement remain incomplete. |
| PHY-30 | usb_phy_tx_line_integrity_test | usb_phy_tx_line_integrity_test | Directed patterns and per-clock TX wire stability checking added; reset-in-TX uses a separate test; simulation remains required. |
| PHY-31 | usb_phy_tx_inter_packet_gap_test | usb_phy_tx_inter_packet_gap_test, usb_phy_slave_turnaround_test | DUT-to-DUT gap is measured; minimum is checked only when MIN_TX_GAP_BITS is supplied. Direction and phase sweeps remain incomplete. |
| PHY-32 | usb_phy_tx_max_length_test | usb_phy_tx_max_length_test | Added five long packets with FF, 7F, 00, alternating and random patterns at each speed. Protocol-valid PID/CRC remains a SIE concern; simulation required. |
| PHY-33 | usb_phy_tx_sie_contract_violation_test | usb_phy_underrun_test | Underrun path only; full SIE protocol-violation suite not implemented. |
| PHY-34 | usb_phy_tx_latency_phase_test | usb_phy_tx_latency_phase_test | Eight divider-enable offsets at three speeds; signed latency, event order and TX wire checks. Absolute latency acceptance bounds await the design timing contract. |
