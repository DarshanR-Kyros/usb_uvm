# SIE dependency, malformed RX, and elastic-buffer checks

## Structural SIE valid/ready dependency

sim/check_sie_ready_cone.py checks a flattened Yosys JSON netlist for a combinational path from a source module input sie_ready to its output sie_valid. It treats register data and clocks as sequential boundaries, traces asynchronous reset/set controls and transparent latches, and reports unresolved cells, undriven nets, and missing ports as BLOCKED. It does not prove timing or protocol correctness.

The supplied project has no SIE source RTL. Therefore the actual dependency result is BLOCKED until the source module and its complete dependencies are supplied and synthesized to flattened JSON. Example, adapting file and module names:

    yosys -p 'read_verilog -sv sie_source.sv; hierarchy -check -top sie_source; proc; flatten; opt; write_json sie_source.json'
    python3 check_sie_ready_cone.py sie_source.json sie_source sie_valid sie_ready

The script uses exit 0 for no path, 1 for a path, 2 for blocked. It was checked using synthetic JSON fixtures for combinational logic, a flip-flop, asynchronous reset, latch and unresolved cells. Those fixtures are not the actual SIE RTL.

## Malformed RX

usb_phy_rx_line_bit_positions_test injects SE1 after early, middle and late payload bits. It checks the allowed intact prefix, top-level error indications, and clean recovery at each speed.

usb_phy_rx_partial_positions_test terminates at bit positions 3, 11 and 27, checks detector activity, complete data prefix, byte-qualified EOP, alignment indication and recovery. It assumes the supplied default ALIGN_IN_RXERROR=0. The no-complete-byte EOP is observed through the read-only dut.dut_rx.eop_det probe.

usb_phy_hs_early_stuff_eop_test injects a stuff violation before the first complete HS byte. It checks the internal EOP detector, absence of output bytes and LS/FS-style stuffing error, and clean packet recovery. It retains the required HS result even though the supplied CDR disables HS.

The fault_matrix target runs other combinations, with the early HS case delegated to the dedicated test. Checks for stuck-line, malformed EOP and partial-byte status rely on the described PHY architecture; exact outcomes and observation windows must be confirmed with the designer.

## Elastic buffer

usb_phy_eb_checker models admitted tokens in order, checks occupancy and data-token admission, and checks the final-byte/end-token collision is retained. Coverage samples every occupancy value, simultaneous push/pop, read/write pointer wraps, collision and selected simultaneous error combinations. It uses read-only probes into dut.dut_rx.u_eb, so hierarchy changes require updating top_tb.

usb_phy_elastic_boundary_test fills through the last data slot, drains repeatedly and checks both pointer wraps. usb_phy_eb_end_collision_test sweeps packet length and peer phase and fails its coverage objective if no end-token collision is observed. Separate tests combine overflow with line, alignment and stuffing conditions and follow with clean traffic. HS stuffing uses EOP semantics.

    make run TEST=usb_phy_rx_line_bit_positions_test USB_SPEED=1 SEED=1
    make run TEST=usb_phy_rx_partial_positions_test USB_SPEED=2 SEED=1
    make run TEST=usb_phy_hs_early_stuff_eop_test USB_SPEED=2 SEED=1
    make run TEST=usb_phy_elastic_boundary_test USB_SPEED=1 SEED=1
    make run TEST=usb_phy_eb_end_collision_test USB_SPEED=1 SEED=1
    make buffer_sweep SEED=1
    make fault_matrix SEED=1

No SystemVerilog compilation, UVM simulation or coverage closure was performed. A test or coverage target that has been written is not an executed pass. The complete fault-position and simultaneous-error coverage requested by the plan remains dependent on actual coverage measurement and any behavior contract clarifications.
