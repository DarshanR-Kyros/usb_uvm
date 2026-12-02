// USB 2.0 section 7.1.18: minimum opposite-direction interpacket delay.
// Sample the resolved digital bus at the system clock. This checker assumes
// an ideal shared bus, so sender and receiver see the same transition.
module usb_phy_turnaround_spec_checker(usb_phy_if phy_if,usb_bus_if bus_if);
  import usb_phy_pkg::*;
  import uvm_pkg::*;
  int unsigned cycle,last_eop_cycle;
  int last_owner,previous_owner;
  logic [1:0] previous_line;
  bit have_eop;
  int owner,period,minimum_clocks;
  logic [1:0] line,j_state;
  always @(negedge phy_if.clk or negedge phy_if.rst_n) begin
    if(!phy_if.rst_n || !phy_if.usb_turnaround_check_enable) begin
      cycle=0;last_eop_cycle=0;last_owner=0;previous_owner=0;
      previous_line=2'bxx;have_eop=0;
    end else begin
      cycle++;
      owner=bus_if.phy_tx_valid ? 1 : bus_if.device_oe ? 2 : 0;
      line={bus_if.bus_dp,bus_if.bus_dm};
      j_state=(phy_if.usb_speed==LS) ? 2'b01 : 2'b10;
      period=(phy_if.usb_speed==LS) ? 320 : (phy_if.usb_speed==FS) ? 40 : 1;
      if(phy_if.usb_speed!=HS && owner!=0 && previous_line==2'b00 && line==j_state) begin
        last_eop_cycle=cycle;last_owner=owner;have_eop=1;
      end else if(phy_if.usb_speed==HS && previous_owner!=0 && owner==0) begin
        last_eop_cycle=cycle;last_owner=previous_owner;have_eop=1;
      end
      if(owner!=0 && previous_owner==0 && have_eop && owner!=last_owner) begin
        minimum_clocks=(phy_if.usb_speed==HS ? 8 : 2)*period;
        if(cycle-last_eop_cycle<minimum_clocks)
          uvm_report_error("USB_TURN_SPEC",$sformatf(
            "speed=%0d opposite-direction gap=%0d clocks minimum=%0d",
            phy_if.usb_speed,cycle-last_eop_cycle,minimum_clocks),UVM_NONE);
        else
          uvm_report_info("USB_TURN_SPEC",$sformatf(
            "speed=%0d opposite-direction gap=%0d clocks minimum=%0d",
            phy_if.usb_speed,cycle-last_eop_cycle,minimum_clocks),UVM_LOW);
        have_eop=0;
      end
      previous_owner=owner;
      previous_line=line;
    end
  end
endmodule
