module reset_sync(
    input clk_i,
    input rstn_i,
    output sync_rstn_o
    );

logic rst_sync0;
logic rst_sync1;

always_ff@(posedge clk_i or negedge rstn_i) begin
    if(!rstn_i) begin
        rst_sync0 <= 1'b0;
        rst_sync1 <= 1'b0;
    end else begin
        rst_sync0 <= 1'b1;
        rst_sync1 <= rst_sync0;
    end
end

assign sync_rstn_o = rst_sync1;

endmodule
