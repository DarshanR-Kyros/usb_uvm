// USB PHY latest RTL and UVM compilation order
+incdir+../rtl/phy_top
+incdir+../rtl/phy_rx
+incdir+../rtl/phy_tx
+incdir+../interfaces
+incdir+../apb_agent
+incdir+../serial_agent
+incdir+../env
+incdir+../test
+incdir+../test_pkg

../rtl/phy_top/pkg.sv
../rtl/phy_top/usb_clk_div.sv

../rtl/phy_tx/bit_enable.sv
../rtl/phy_tx/piso.sv
../rtl/phy_tx/bit_stuffer.sv
../rtl/phy_tx/nrzi_encoder.sv
../rtl/phy_tx/tx_data_line_state_converter.sv
../rtl/phy_tx/eop.sv
../rtl/phy_tx/tx_phy_mux.sv
../rtl/phy_top/phy_tx_top.sv

../rtl/phy_rx/line_state_detector.sv
../rtl/phy_rx/bus_reset.sv
../rtl/phy_rx/rx_ctrl.sv
../rtl/phy_rx/sync_eop_detector.sv
../rtl/phy_rx/nrzi_decoder.sv
../rtl/phy_rx/bit_unstuffer.sv
../rtl/phy_rx/sipo.sv
../rtl/phy_rx/usb_elbuffer.sv
../rtl/phy_top/phy_rx_top.sv

../rtl/phy_rx/sync_deglitch.sv
../rtl/phy_rx/err.sv
../rtl/phy_rx/phase_acc.sv
../rtl/phy_rx/over.sv
../rtl/phy_rx/ls_fs_top.sv
../rtl/phy_rx/hs.sv
../rtl/phy_top/top_ls_fs_hs.sv
../rtl/phy_top/phy_top.sv

../interfaces/usb_phy_if.sv
../interfaces/usb_bus_if.sv
../env/usb_phy_top_assertions.sv
../env/usb_phy_turnaround_spec_checker.sv
../env/usb_phy_eb_checker.sv
../test_pkg/usb_phy_tb_pkg.sv
../env/top_tb.sv
