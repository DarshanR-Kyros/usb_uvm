`timescale 1ns/1ps

module top_tb;

    import uvm_pkg::*;
    import uart_test_pkg::*;  

    `include "uvm_macros.svh"


    logic clk;
    logic rst;
    initial clk=0;
    always #10 clk=~clk;

    // Reset: assert for 10 cycles then release
    initial begin
        rst=1'b1;
        @(negedge clk);
        rst = 1'b0;
        repeat(10) @(posedge clk);
        @(negedge clk);
        rst = 1'b1;
        `uvm_info("TOP","presetn released",UVM_NONE)
    end

    //interface
    uart_if uintf(.clk(clk),.rst(rst));
    apb_intf aintf(.clk(clk),.rst(rst));

 
    //DUT
    uart_top #(.WIDTH(WIDTH),.CLK_FREQ(CLK_FREQ),.BAUD_RATE(BAUD_RATE),.REG_WIDTH(REG_WIDTH),.DEPTH(DEPTH),.ADDR_WIDTH(ADDR_WIDTH)) 
    dut(.pclk(clk),.presetn(rst), .paddr(aintf.paddr),.psel(aintf.psel),.penable(aintf.penable),.pwrite(aintf.pwrite),
    .pwdata(aintf.pwdata),.rx(uintf.rxd),.tx_out(uintf.txd),.prdata(aintf.prdata),.pready(aintf.pready),.pslverr(aintf.pslverr));

    // asserions
  /*  bind uart_top uart_assertions u_assert (
       .pclk    (pclk),
       .presetn (presetn),
       .paddr   (paddr),
       .psel    (psel),
       .penable (penable),
       .pwrite  (pwrite),
       .pwdata  (pwdata),
       .prdata  (prdata),
       .pready  (pready),
       .pslverr (pslverr),
       .txd     (tx_out),
       .rxd     (rx)
   );*/
   
     initial begin
        uvm_config_db #(virtual uart_if) :: set(null,"*","vif",uintf);     
        uvm_config_db #(virtual apb_intf) :: set(null,"*","vif1",aintf);     
   

        run_test("uart_test");
    end

     initial begin
        $shm_open("uart_wave.shm");
        $shm_probe("ACTMF");
    end


endmodule
