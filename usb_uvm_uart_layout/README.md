# USB 2.0 PHY UVM environment

This environment targets the supplied latest phy_top and preserves its LS, FS and HS byte and line interfaces. The latest RTL includes a two-flop/negedge HS retimer and an LS/FS phase-counter receiver. The PHY top accepts analog_d_plus and analog_d_minus. It has no analog_enable or analog_serial port. Those names may appear as legacy peer metadata in the testbench and do not control the DUT.

Use docs/LATEST_RTL_INTEGRATION.md for the interface comparison, test-plan scope, limitations and current verification status. Older architecture and sign-off documents in this archive describe earlier RTL versions.

From sim with Cadence Xcelium and its UVM library:

    make compile
    make run TEST=usb_phy_rx_directed_test USB_SPEED=1 SEED=1
    make run TEST=usb_phy_hs_rx_required_test USB_SPEED=2 SEED=1
    make run TEST=usb_phy_hs_timing_edges_test USB_SPEED=2 SEED=1
    make run TEST=usb_phy_fault_test USB_SPEED=2 FAULT=2 SEED=1
    make regression SEED=1

USB_SPEED 0, 1, 2 correspond to LS, FS, HS. HS RX expected packets are always scored. Full regression records missing system interfaces and other unmet design dependencies as blocked.

No build or simulation was executed for this integration. The user-provided LS and FS logs refer to a prior flat RTL file list and cannot establish behavior of the newly attached RTL.
