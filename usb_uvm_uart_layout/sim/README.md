# Simulation

Run commands from this directory with Cadence Xcelium and UVM support.

    make compile
    make run TEST=usb_phy_rx_directed_test USB_SPEED=0 SEED=1
    make run TEST=usb_phy_rx_directed_test USB_SPEED=1 SEED=1
    make run TEST=usb_phy_hs_rx_required_test USB_SPEED=2 SEED=1
    make run TEST=usb_phy_hs_timing_edges_test USB_SPEED=2 SEED=1
    make run TEST=usb_phy_fault_test USB_SPEED=2 FAULT=2 SEED=1
    make phase_sweep SEED=1
    make buffer_sweep SEED=1
    make fault_matrix SEED=1
    make rate_sweep CLK_HZ_VALUES="480000000" USB_ROLE=0
    make regression SEED=1

Speed values are 0 LS, 1 FS, 2 HS. HS receive data and packet boundaries are required by the scoreboard. The new RTL has a clocked HS retimer, which still needs to be checked against the specified source timing and clock tolerance. Random tests may select speeds per packet regardless of the starting USB_SPEED.

The TB clock has 1 ns time unit and 1 fs precision to generate the 480 MHz clock accurately. The new CDR top has no receiver-enable, analog_serial, lock or loss port. Legacy peer fields with those names do not control this DUT. The fixed +/-4-clock CDR cadence diagnostic in usb_phy_cdr_plan_test is a testbench assumption for the included directed stimulus; confirm it with the CDR architecture before sign-off.

Regression logs are generated under logs. A full run returns nonzero for a failing test or an explicitly blocked interface. See ../docs/LATEST_RTL_INTEGRATION.md and ../docs/LATEST_STATUS.md for details.
