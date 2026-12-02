module thr #(
    parameter WIDTH = 8
)(
    input  logic               clk_w,
    input  logic               clk_r,
    input  logic               rst_n,
    input  logic               rrst_n,
    input  logic               tx_clr,
    input  logic               mdr,
    output  logic               valid,
    input  logic               write_enable,
    input  logic               tsr_load,        // clk_r domain: load TSR now
    input  logic [WIDTH-1:0]   thr_data_in,
    output logic [WIDTH-1:0]   thr_data_out,
    output logic               thr_empty,       // clk_w domain, combinational
    output logic               thr_full         // clk_w domain, registered
);

    // -------------------------------------------------------------------------
    // tx_clr – 2-FF sync into clk_w
    // -------------------------------------------------------------------------
    logic tx_clr_w1, tx_clr_wsync;
    always_ff @(posedge clk_w or negedge rst_n) begin
        if (!rst_n) {tx_clr_wsync, tx_clr_w1} <= 2'b00;
        else        {tx_clr_wsync, tx_clr_w1} <= {tx_clr_w1, tx_clr};
    end

localparam int RD_CNT_MAX   = 20;
    localparam int RD_CNT_WIDTH = $clog2(RD_CNT_MAX+1);

    logic [RD_CNT_WIDTH-1:0] rd_count;
logic [4:0]mdr_1 ;
assign mdr_1 = mdr ? 5'd13 : 5'd16;
    // -------------------------------------------------------------------------
    // tx_clr – 2-FF sync into clk_r
    // -------------------------------------------------------------------------
   /* logic tx_clr_r1, tx_clr_rsync;
    always_ff @(posedge clk_r or negedge rst_n) begin
        if (!rst_n) {tx_clr_rsync, tx_clr_r1} <= 2'b00;
        else        {tx_clr_rsync, tx_clr_r1} <= {tx_clr_r1, tx_clr};
    end
*/

    // -------------------------------------------------------------------------
    // tsr_load CDC  (clk_r ? clk_w)  –  TOGGLE HANDSHAKE
    //
    //  Step 1 (clk_r): each rising edge of tsr_load toggles tgl_r
    //  Step 2 (clk_w): 2-FF sync of tgl_r  ?  tgl_w1, tgl_w2
    //  Step 3 (clk_w): edge detect tgl_w1 ^ tgl_w2  ?  tsr_pulse_w
    //                  (one clk_w-wide pulse, minimum CDC latency = 2 clk_w)
    // -------------------------------------------------------------------------
    logic tgl_r;                        // toggle FF, clk_r domain
    logic tgl_w1, tgl_w2, tgl_w3;              // 2-FF synchroniser, clk_w domain
    logic tsr_pulse_w;                  // single clk_w pulse

    // Toggle on every rising edge of tsr_load (clk_r)
    always_ff @(posedge clk_r or negedge rrst_n) begin
        if      (!rrst_n)  
	     tgl_r <= 1'b0;
      //  else if (tx_clr_rsync) tgl_r <= 1'b0;
        else if (tsr_load && rd_count==mdr_1-5'd2)  
	   tgl_r <= ~tgl_r;
    end

    // 2-FF synchroniser in clk_w + edge detect
   /* always_ff @(posedge clk_w or negedge rst_n) begin
        if (!rst_n) begin
            tgl_w1    <= 1'b0;
            tgl_w2    <= 1'b0;
        end else if (tx_clr_wsync) begin
            tgl_w1    <= 1'b0;
            tgl_w2    <= 1'b0;
        end else begin
            tgl_w1    <= tgl_r;
            tgl_w2    <= tgl_w1;
        end
    end */

 always_ff @(posedge clk_w or negedge rst_n) begin
        if (!rst_n) begin
            tgl_w1    <= 1'b0;
            tgl_w2    <= 1'b0;
            tgl_w3    <= 1'b0;
	    
        end else begin
            tgl_w1    <= tgl_r;
            tgl_w2    <= tgl_w1;
            tgl_w3    <= tgl_w2;
	    
        end
    end

    // Pulse fires whenever tgl_w1 ? tgl_w2  (any toggle edge)
 //   assign tsr_pulse_w = tgl_w1 ^ tgl_w2;


    // Pulse fires whenever tgl_w2 ? tgl_w3  (any toggle edge)
    assign tsr_pulse_w = tgl_w2 ^ tgl_w3;

    // -------------------------------------------------------------------------
    // Data register + thr_full  (clk_w domain)
    //
    //  Priority (when both tsr_pulse_w and write_enable arrive same cycle):
    //    write_enable wins ? data is kept, thr_full stays HIGH
    //    (the TSR was just loaded; CPU is already writing new data)
    // -------------------------------------------------------------------------
    logic [WIDTH-1:0] reg_data;

    always_ff @(posedge clk_w or negedge rst_n) begin
        if (!rst_n) begin
            reg_data <= '0;
            thr_full <= 1'b0;
        end else if (tx_clr_wsync) begin
            reg_data <= '0;
            thr_full <= 1'b0;
        end else begin
            // Write takes priority over clear
            if (write_enable && !thr_full) begin
                reg_data <= thr_data_in;
                thr_full <= 1'b1;
            end else if (tsr_pulse_w) begin
                thr_full <= 1'b0;           // TSR consumed the byte
                reg_data <= '0;
            end
        end
    end

 
    logic                    internal_read_enable;

    assign internal_read_enable = tsr_load & (rd_count == mdr_1-5'd2);

    always_ff @(posedge clk_r or negedge rrst_n) begin
        if (!rrst_n) begin
            rd_count <= '0;
        end 
         else if (tsr_load) begin
            if (rd_count == mdr_1-5'd1)
                rd_count <= '0;
            else
                rd_count <= rd_count + RD_CNT_WIDTH'(1);
        end else begin
            rd_count <= '0;
        end
    end

logic thr_full1;
logic thr_full2;
always@(posedge clk_r or negedge rrst_n)begin
if(!rrst_n)begin

thr_full1<='0;
thr_full2<='0;

end
else begin
thr_full1 <= thr_full;
thr_full2 <= thr_full1;

end

end


logic do_read;
    // thr_empty: purely combinational inverse of thr_full (clk_w domain)
   assign thr_empty = ~thr_full2;
    
 assign do_read  = internal_read_enable & ~thr_empty;

    // -------------------------------------------------------------------------
    // thr_data_out  (clk_r domain)
    // Captures reg_data on the clk_r edge where tsr_load is asserted
    // -------------------------------------------------------------------------
    always_ff @(posedge clk_r or negedge rrst_n) begin
        if      (!rrst_n)  begin
	        thr_data_out <= '0;
		valid <='0;
	//	thr_empty <='0; 
	end	
      //  else if (tx_clr_rsync) thr_data_out <= '0;
        else if (do_read )  begin  
		 thr_data_out <= reg_data;
	//	thr_empty <='1; 
		valid <='1;
		end

	 else   begin  
		// thr_data_out <='0;
	//	thr_empty <='0; 
		valid<='0;
		end

    end


endmodule


