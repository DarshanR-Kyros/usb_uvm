`timescale 1ns/1fs
// PHY-29: USB 2.0 section 7.1.11 bit-rate check of the TX tick generator.
// The role parameter selects the USB tolerance; select ROLE=2 only when the
// design is a low-speed-only function, ROLE=1 for full-speed-only, and
// ROLE=0 for a host, hub or high-speed-capable function.
module usb_speed_tick_rate_tb #(
  parameter int CLK_HZ=480_000_000,
  parameter int ROLE=0
);
  import usb_phy_pkg::*;
  logic clk,rst_n,bit_tick;
  speed_t usb_speed;
  realtime half_period_ns;
  realtime previous_edge,elapsed_ns,rate_hz,ppm;
  int ticks,cycles,ppm_limit;
  usb_speed_tick #(.CLK_HZ(CLK_HZ)) dut (
    .clk(clk),.rst_n(rst_n),.usb_speed(usb_speed),.bit_tick(bit_tick)
  );
  initial begin
    if(CLK_HZ<=0 || ROLE<0 || ROLE>2) $fatal(1,"Invalid CLK_HZ or ROLE");
    half_period_ns=500000000.0/CLK_HZ;
    clk=0;
    forever #(half_period_ns) clk=~clk;
  end
  task automatic check_rate(input speed_t speed,input realtime nominal_hz,input int tolerance_ppm);
    @(negedge clk);rst_n=0;usb_speed=speed;
    repeat(4) @(negedge clk);
    rst_n=1;ticks=0;cycles=0;previous_edge=0;elapsed_ns=0;
    while(ticks<1025 && cycles<2_000_000) begin
      @(posedge clk);
      if(bit_tick===1'b1) begin
        if(ticks==0) previous_edge=$realtime;
        if(ticks==1024) elapsed_ns=$realtime-previous_edge;
        ticks++;
      end
      cycles++;
    end
    if(ticks!=1025 || elapsed_ns<=0)
      $fatal(1,"Missing bit ticks speed=%0d observed=%0d",speed,ticks);
    rate_hz=1024.0*1.0e9/elapsed_ns;
    ppm=(rate_hz-nominal_hz)*1.0e6/nominal_hz;
    $display("RATE clk=%0d speed=%0d rate=%0.3f Hz error=%0.3f ppm limit=%0d",CLK_HZ,speed,rate_hz,ppm,tolerance_ppm);
    if(ppm > tolerance_ppm || ppm < -tolerance_ppm)
      $fatal(1,"USB signaling rate outside tolerance");
  endtask
  initial begin
    rst_n=0;usb_speed=FS;
    ppm_limit=(ROLE==2) ? 15000 : 500;
    check_rate(LS,1500000.0,ppm_limit);
    ppm_limit=(ROLE==1) ? 2500 : 500;
    if(ROLE!=2) check_rate(FS,12000000.0,ppm_limit);
    if(ROLE==0) check_rate(HS,480000000.0,500);
    $display("PASS USB tick rate CLK_HZ=%0d ROLE=%0d",CLK_HZ,ROLE);
    $finish;
  end
endmodule
