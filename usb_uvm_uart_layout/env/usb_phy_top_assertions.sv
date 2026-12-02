// Simulation assertions at the existing phy_top testbench interface.
// These are protocol/integration safety properties; the scoreboard checks
// packet data, encoding and timing. No RTL hierarchy or internal state used.
module usb_phy_top_assertions (
    usb_phy_if phy_if,
    usb_bus_if bus_if
);
  import usb_phy_pkg::*;
  import uvm_pkg::*;

  a_rx_sop_valid: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    phy_if.rx_sop |-> phy_if.RxValid)
    else $error("RX SOP without RxValid");

  a_rx_eop_valid: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    phy_if.rx_eop |-> phy_if.RxValid)
    else $error("RX EOP without RxValid");

  a_rx_valid_active: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    phy_if.RxValid |-> phy_if.RxActive)
    else $error("RxValid outside RxActive");

  a_rx_error_active: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    phy_if.RxError |-> phy_if.RxActive)
    else $error("RxError outside RxActive");

  a_sie_rx_register_hold: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    !phy_if.sie_clk_en |=>
      $stable({phy_if.DataOut,phy_if.RxValid,phy_if.RxActive,
               phy_if.RxError,phy_if.LineState,phy_if.rx_sop,
               phy_if.rx_eop,phy_if.rx_stuff_err,phy_if.rx_align_err,
               phy_if.rx_line_err,phy_if.rx_sync_err,phy_if.rx_bus_reset,
               phy_if.rx_eb_overflow}))
    else $error("RX SIE-facing output changed without sie_clk_en");

  a_eb_overflow_error: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    phy_if.rx_eb_overflow && phy_if.RxActive |-> phy_if.RxError)
    else $error("RX elastic-buffer overflow without packet RxError");

  a_sie_stall_stable: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    phy_if.sie_valid && !(phy_if.sie_clk_en && phy_if.sie_ready) |=>
      phy_if.sie_valid &&
      $stable({phy_if.sie_data,phy_if.sie_sop,phy_if.sie_eop,
               phy_if.sof_packet,phy_if.usb_speed}))
    else uvm_report_error("SIE_STALL","SIE changed valid byte or tags under backpressure",UVM_NONE);

  // SIE source contract. Packet-boundary state advances only on the
  // divided-enable handshake used by the supplied PHY interface.
  logic sie_packet_open, tx_active_previous;
  always_ff @(posedge phy_if.clk or negedge phy_if.rst_n) begin
    if (!phy_if.rst_n) begin
      sie_packet_open <= 1'b0;
      tx_active_previous <= 1'b0;
    end else begin
      tx_active_previous <= phy_if.tx_valid;
      if (phy_if.sie_clk_en && phy_if.sie_valid && phy_if.sie_ready) begin
        if (phy_if.sie_eop) sie_packet_open <= 1'b0;
        else if (phy_if.sie_sop) sie_packet_open <= 1'b1;
      end else if (tx_active_previous && !phy_if.tx_valid)
        sie_packet_open <= 1'b0;
    end
  end

  a_sie_valid_known: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    !$isunknown(phy_if.sie_valid))
    else uvm_report_error("SIE_VALID_UNKNOWN","SIE valid is unknown",UVM_NONE);

  a_sie_data_known: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    phy_if.sie_valid |-> !$isunknown({phy_if.sie_data,phy_if.sie_sop,
                                      phy_if.sie_eop,phy_if.sof_packet}))
    else uvm_report_error("SIE_DATA_UNKNOWN","SIE offered unknown data or packet tags",UVM_NONE);

  a_sie_first_byte_sop: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    (phy_if.sie_valid && !sie_packet_open) |-> phy_if.sie_sop)
    else uvm_report_error("SIE_MISSING_SOP","SIE offered first packet byte without SOP",UVM_NONE);

  a_sie_no_second_sop: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    (phy_if.sie_valid && sie_packet_open) |-> !phy_if.sie_sop)
    else uvm_report_error("SIE_SECOND_SOP","SIE offered a second SOP before EOP",UVM_NONE);

  a_no_bus_contention: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    !(bus_if.device_oe && phy_if.tx_valid))
    else $error("DUT TX and external peer drove simultaneously");

  a_local_tx_squelch: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    phy_if.tx_valid |-> !phy_if.analog_enable)
    else $error("Testbench analog receiver enabled during local TX");

  a_hs_no_bus_reset: assert property (@(posedge phy_if.clk)
    disable iff (!phy_if.rst_n)
    phy_if.usb_speed==HS |-> !phy_if.rx_bus_reset)
    else $error("LS/FS bus-reset indication during HS");
endmodule
