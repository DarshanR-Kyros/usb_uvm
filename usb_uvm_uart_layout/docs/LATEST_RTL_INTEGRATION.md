# Latest HS-capable RTL integration

## Interface and implementation

- The attached RTL is kept under rtl/phy_top, rtl/phy_rx and rtl/phy_tx. sim/filelist.f now refers to the supplied locations and includes each selected module once. TB-only interfaces are in interfaces/.
- phy_top has 27 ports. Its CDR inputs are analog_d_plus and analog_d_minus. The older analog_enable and analog_serial ports are absent. Their remaining peer fields are legacy metadata and do not affect DUT operation.
- usb_cdr_top selects usb_hs_cdr at HS and usb_fs_ls_cdr_core at LS/FS. The HS block synchronizes the inputs on posedge and samples them on negedge, with a 480 MHz clock. This is a source-level implementation description, not evidence of full USB HS clock-tolerance compliance.
- The top does not provide a receiver-disable control during local TX. The shared bus connects to the DUT receiver during local transmission. No artificial RX gating is inserted. Any local receive indication and its specified expected handling need the designer's top-level contract.
- The new CDR has no lock FSM, lock flag, external receiver-enable or analog_serial input. Old lock/acquire/loss and receiver-disable test assumptions have been removed from the CDR plan test. LS/FS phase_valid is exposed as a read-only diagnostic; it is not labeled as lock.
- The package and CDR implementation use 00 LS, 01 FS, 10 HS. A comment in rtl/phy_top/top_ls_fs_hs.sv says 0 FS and 1 LS, which conflicts with the package and LS/FS core's constants. No RTL was edited.
- top_tb explicitly sets 1 ns time unit and 1 fs precision. The attached top had its timescale directive commented out. The earlier FS log shows 40-cycle segments separated by 80 displayed time units. If those units are ns, that represents 80 ns rather than the nominal 83.333 ns FS bit time. Check the simulator's previous time unit before attributing the earlier data mismatch to this difference.

## Checks and assumptions

- usb_phy_cdr_plan_test scores peer packets at LS/FS/HS and requires recovered strobes. LS/FS directed trials include phase offsets and one-clock jitter. The test also checks strobe intervals using a nominal +/-4 system-clock window after initial samples; this is a TB assumption, not a USB compliance limit.
- HS peer, scoreboard, error scenarios and timing tests remain enabled. The time-based HS peer includes fractional-bit offsets and rate variation, so it can expose clock-tolerance limitations in the HS retimer.
- usb_phy_line_state_test checks SIE LineState against the registered recovered line and uses the RX scoreboard for byte correctness. It does not equate the immediate external pins with a retimed HS output.
- Signal paths for EB and EOP diagnostics refer to dut.dut_rx.u_eb and dut.dut_rx.eop_det in the supplied RTL. A hierarchy change requires probe updates.
- Latest HS fault modes check SE1, the HS stuffing-violation termination rule, HS idle SE0 and malformed SYNC, followed by scored clean recovery. The reset-boundary test also checks that HS idle does not assert the LS/FS reset output and then requires a clean HS RX packet.

## Missing test-plan interfaces and evidence

PHY-05 receiver-enable and lock/loss controls/status are not exposed by this RTL. PHY-22 through PHY-25 need chirp, power-state, port/termination or test-mode interfaces or a higher-level DUT. The SIE source RTL, the supported CLK_HZ list, and component-specific latency/turnaround bounds are still needed for their corresponding requirements. See sim/blocked_plan_cases.tsv.

The test plan is not fully implemented or covered. In particular, packet-error outcomes, phase/gap combinations and coverage closure require further work and design-contract review. Assertions and tests are source-level changes and have not been compiled or simulated in this environment.

## Prior logs

The attached LS/FS logs contain results from an older file list that referenced flat rtl/pkg.sv and rtl/top.sv. They are not results for this latest RTL. The LS log reports zero UVM errors; the FS log reports byte mismatches and an alignment error. Their origin and clock precision need to be verified by rerunning against the latest source.
