
`timescale 1ns/1ps

module uart_top #(
		parameter CLK_FREQ = 50_000_000,
		parameter BAUD_RATE  = 115200,
		 parameter WIDTH      = 8,
		parameter  OUT_WIDTH =32,
		parameter REG_WIDTH=8,
 		 parameter DEPTH      = 16,
		  parameter ADDR_WIDTH = 8
)
(

  input  logic                      pclk,         
  input  logic                      presetn,
  input  logic [ADDR_WIDTH-1:0]     paddr,
  input  logic                      psel,
  input  logic                      penable,
  input  logic                      pwrite,
  input  logic [WIDTH-1:0]	    pwdata,


    input  logic   		rx,
     output logic 		tx_out,
    output logic [OUT_WIDTH-1:0] 	prdata,
    output logic                pready,
    output logic                pslverr,


//event output
output logic [7:0]  dbg_event_id,
output logic [31:0] dbg_payload

);

//   logic [7:0]  dbg_event_id ;         
  // logic [31:0] dbg_payload ;      // RX Top Outputs
         logic pe, fe, bi, oe;
	 logic rx_empty;
	//  logic [WIDTH-1:0] rdata;  
	  logic [WIDTH-1:0] r_data;  
	  logic [WIDTH-1:0] data_in; 
 logic              tx_full;
//logic             	tx_empty;


logic rx1;
logic data_wr_en; 
logic data_rd_en; 
logic [REG_WIDTH-1:0] LCR_OUT;
logic [REG_WIDTH-1:0] LCR_OUT1;

logic [REG_WIDTH-1:0] FCR_OUT ; 
logic [REG_WIDTH-1:0] FCR_OUT1 ; 
logic [REG_WIDTH-1:0] DLL_OUT;
logic [REG_WIDTH-1:0] DLH_OUT;
logic [REG_WIDTH-1:0] MDR_OUT; 
//logic [REG_WIDTH:0] LSR;
//logic [REG_WIDTH-1:0] THR;      

//logic [REG_WIDTH-1:0] fcr_out;
//logic [REG_WIDTH-1:0] fcr_out2;
logic [REG_WIDTH-1:0] lcr_out1;
logic [REG_WIDTH-1:0] lcr_out2;
  logic             tsr_shift; 
  logic             thr_empty_reg;
logic 		    fifo_empty_reg; 
logic baud_tick;
logic rx_baud_clk;
logic bclk;
logic mux_sync;

logic MDR_SYNC;
  /* ndff_sync u_sync_mdr (
        .pclk     (bclk),
        .rst_n    (presetn),
        .data_in  (MDR_OUT[0]),
        .data_out (MDR_SYNC)
    );*/

logic bclk_rstn;

 reset_sync i_bclk_rstn_sync (
        .clk_i(bclk),
        .rstn_i(presetn),
        .sync_rstn_o(bclk_rstn)
    ); 
 
 logic rx_baud_rstn;
  reset_sync i_rx_baud_clk_rst_sync (
        .clk_i(rx_baud_clk),
        .rstn_i(presetn),
        .sync_rstn_o(rx_baud_rstn)
    );


logic mdr1;
 always@(posedge bclk or negedge bclk_rstn)begin
if(!bclk_rstn)begin
	MDR_SYNC<='0;
	mdr1 <='0;
end
else begin
	mdr1<=MDR_OUT[0];
	MDR_SYNC <=mdr1;


end

end

/*
    ndff_sync1 rxx (
        .pclk     (bclk),
        .rst_n    (presetn),
        .data_in  (rx),
        .data_out (rx1)
    );
*/
logic rx_sync;
always@(posedge bclk or negedge bclk_rstn)begin
if(!bclk_rstn)begin
	rx1<='1;
	rx_sync <='1;
end
else begin
	rx_sync<=rx;
	rx1 <=rx_sync;


end

end

// comented dur to cdc pair fanout issue using the same synchronou ndff scheme two times
/*logic mux_sync2;

 ndff_sync u_sync_mux2 (
        .pclk     (bclk),
        .rst_n    (presetn),
        .data_in  (mux_sync),
        .data_out (mux_sync2)
    );
*/



logic mux_sync_reg;

always@(posedge bclk or negedge bclk_rstn)begin
if(!bclk_rstn) begin
	lcr_out1 <='0;
end
else if(mux_sync_reg)begin

lcr_out1 <= LCR_OUT;

end
else lcr_out1 <= lcr_out1;

end


logic tx_clr;
 ndff_sync u_sync_tx_clr (
        .pclk     (pclk),
        .rst_n    (presetn),
        .data_in  (FCR_OUT[2]),
        .data_out (tx_clr)
    );
logic  tx_start;
//logic  tx_done;
 tx_top #(
    .WIDTH      (WIDTH),
    .DEPTH      (DEPTH),
    .REG_WIDTH  (REG_WIDTH), 
    .ADDR_WIDTH (ADDR_WIDTH)
  ) u_uart_top (
    .clk_w      (pclk),
  //  .clk_r         (baud_tick),
    .bclk       (bclk),
    .rst_n       (presetn),
    .brst_n      (bclk_rstn),
    .break_control (lcr_out1[6]),
    .mdr         (MDR_SYNC),
    .sel         (FCR_OUT[0]),
    .bus_data_in (data_in),
    .bus_wr_en   (data_wr_en),
    .tx_clr      (tx_clr),
    .wls         (lcr_out1[1:0]),
    .pen         (lcr_out1[3]),
    .eps         (lcr_out1[4]),
    .sp          (lcr_out1[5]),
    .stb         (lcr_out1[2]),
    //.THR(THR),
    .bus_full    (tx_full),
  //  .bus_empty   (tx_empty),//
    .tx_out      (tx_out),
    .tsr_shift   (tsr_shift),
    .thr_empty_sig   (thr_empty_reg),   // changed due to cdc 
    .fifo_empty_reg   (fifo_empty_reg),   // changed due to cdc 
    .tx_start  (tx_start)
   // .tx_done   (tx_done)
  );
/*assign lcr_out2 = {dlab_sync,bc_sync,sp_sync,eps_sync,pen_sync,stb_sync,wls2_sync,wls_sync};*/
logic rxclr_sync;
 ndff_sync u_sync_rxclr (
        .pclk     (rx_baud_clk),
        .rst_n    (rx_baud_rstn),
        .data_in  (FCR_OUT1[1]),
        .data_out (rxclr_sync)
    );
 ndff_sync u_sync_mux1 (
        .pclk     (bclk),
        .rst_n    (bclk_rstn),
        .data_in  (mux_sync),
        .data_out (mux_sync_reg)  // changed the mux_sync1 to mux_sync_reg
    );

//assign fcr_out2 = {{REG_WIDTH-2{1'b0}}, rxclr_sync,fifo_mode_sync};


always@(posedge bclk or negedge bclk_rstn)begin
if(!bclk_rstn) begin
	lcr_out2 <='0;
end
else if(mux_sync_reg)begin

lcr_out2 <= LCR_OUT1;

end
else lcr_out2 <= lcr_out2;

end

logic start_bit_detect;
logic data_valid;
      // UART RX TOP
   rx_top#(
    .WIDTH      (WIDTH),
    .REG_WIDTH  (REG_WIDTH), 
    .DEPTH      (DEPTH),
    .ADDR_WIDTH (ADDR_WIDTH) 
  ) u_rx_top (
        .clk_w      (rx_baud_clk),
  	.clk_r      (pclk),
	.bclk	(bclk),
        .rst_n (presetn),
        .brst_n(bclk_rstn),
        .wrst_n(rx_baud_rstn),
        .rx    (rx1),
        .rdata (r_data), 
	.FCR_SYNC(FCR_OUT1[0]) ,
        .LCR   (lcr_out2),
      //  .FCR0   (fifo_mode_sync),
        .FCR1   (rxclr_sync),
	.MDR (MDR_SYNC),
	.data_rd_en (data_rd_en),
        .pe    (pe),
        .fe    (fe),
        .bi    (bi),  
	.oe    (oe), 
	.start_bit_detect(start_bit_detect),
	.data_valid(data_valid),  
	.rx_empty(rx_empty)
	//.rx_full (rx_full) 
    );


/*logic oe_sync;
 ndff_sync u_sync_oe_sync (
        .pclk     (pclk),
        .rst_n    (presetn),
        .data_in  (oe),
        .data_out (oe_sync)
    );*/
logic bi_sync;
 ndff_sync u_sync_bi_sync (
        .pclk     (pclk),
        .rst_n    (presetn),
        .data_in  (bi),
        .data_out (bi_sync)
    );

////////////////////////////////////////////////////////////////////////////////////////

logic thr_empty_sync;
logic thr_empty1;

always@(posedge pclk or negedge presetn)begin
if(!presetn)begin
	thr_empty1 <='1;
	thr_empty_sync <='1;
end
else begin
	thr_empty1 <= thr_empty_reg;
	thr_empty_sync <=thr_empty1;
	end

end

////////////////////////////////////////////////////////////////////////////////////////
/*
logic fifo_empty_sync;
logic fifo_empty1;

always@(posedge pclk or negedge presetn)begin
if(!presetn)begin
	fifo_empty1 <='1;
	fifo_empty_sync <='1;
end
else begin
	fifo_empty1 <= fifo_empty_reg;
	fifo_empty_sync <= fifo_empty1;
	end

end
 */




         // UART RX REGS
       regs #(
    .DATA_WIDTH (WIDTH), 
    .ADDR_WIDTH (ADDR_WIDTH), 
    .OUT_WIDTH   (OUT_WIDTH),
    .REG_WIDTH (REG_WIDTH) 
  ) u_regs (
        . pclk      (pclk),
        . presetn   (presetn), 
	. paddr     (paddr),   
	. psel      (psel),    
	. penable   (penable), 
	. pwrite    (pwrite),  
	. pwdata    (pwdata),  
        . prdata    (prdata),  
        . pready    (pready),  
	. pslverr   (pslverr), 
	. tx_full    (tx_full),
	.indata	     (r_data),
	. rx_empty (rx_empty),
      //  . rx_full  (rx_full), 
        . parity_err  (pe),  
        . framing_err (fe),
        . break_int   (bi_sync), 
	.overrun_err   (oe),
        . thr_empty   (thr_empty_sync),
        . fifo_empty  (fifo_empty_reg),
	. tsr_shift   (tsr_shift),
	.tx_start   ( tx_start),
//	.tx_done    ( tx_done),
	.start_bit_detect(start_bit_detect),
	.data_valid (data_valid),
	.mux_sync(mux_sync),

	. LCR_OUT  (LCR_OUT), 
	. LCR_OUT1  (LCR_OUT1), 
	. FCR_OUT  (FCR_OUT), 
	. FCR_OUT1  (FCR_OUT1), 
	. DLL_OUT  (DLL_OUT), 
	. DLH_OUT  (DLH_OUT), 
        . MDR_OUT  (MDR_OUT),       
//	. LSR      (LSR),
//	. THR      (THR),         
        . data_wr_en(data_wr_en), 
        . data_rd_en(data_rd_en), 
        .data_in (data_in),


	.dbg_event_id(dbg_event_id),
	.dbg_payload (dbg_payload)

);  
  baud_gen #(
        .CLK_FREQ(CLK_FREQ),
	.REG_WIDTH(REG_WIDTH),
        .BAUD_RATE(BAUD_RATE)
    ) dut (
        .clk(pclk),
        .rst_n(presetn),
        .brst_n(bclk_rstn),
        .MDR(MDR_SYNC),
        .DLL(DLL_OUT),
        .DLH(DLH_OUT),
        .bclk(bclk),
        .tx_baud_clk(baud_tick),
	.rx_baud_clk(rx_baud_clk)
    );

endmodule



/*initial begin
$shm_open("wave.shm");
$shm_probe("ACTMF");
end
*/



