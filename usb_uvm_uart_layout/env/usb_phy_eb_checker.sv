// Read-only token and occupancy checker for the optional elastic-buffer probe.
// The model stores the admitted input tokens and compares each read in order.
module usb_phy_eb_checker #(
  parameter int WIDTH=8,
  parameter int DEPTH=16,
  parameter int PREFILL=2
)(
  input logic clk,rst_n,sie_clk_en,
  input logic [1:0] speed,
  input logic push,pop,
  input logic in_valid,in_sop,in_eop,
  input logic ev_end,end_pend,overflow_pending,in_line_err,in_stuff_err,in_align_err,
  input logic [WIDTH-1:0] in_data,
  input logic [WIDTH+3:0] push_ent,head,
  input logic [$clog2(DEPTH):0] level,wr_ptr,rd_ptr,
  input logic start_ok,
  input logic [3:0] end_cnt
);
  logic [WIDTH+3:0] expected[$];
  logic [WIDTH+3:0] item;
  int unsigned write_wraps,read_wraps,collision_count;
  bit last_write_msb,last_read_msb;

  covergroup cg_eb with function sample(logic [1:0] spd,int occupancy,
                    bit writing,bit reading,bit write_wrap,bit read_wrap,
                    bit end_collision,bit overflow,bit line_error,bit stuff_error,bit align_error);
    option.per_instance=1;
    cp_speed: coverpoint spd {bins ls={0};bins fs={1};bins hs={2};}
    cp_level: coverpoint occupancy {
      bins each_level[]={[0:DEPTH]};
    }
    cp_ops: coverpoint {writing,reading} {
      bins idle={0};bins read={1};bins write={2};bins both={3};
    }
    cp_wr_wrap: coverpoint write_wrap {bins wrap={1};}
    cp_rd_wrap: coverpoint read_wrap {bins wrap={1};}
    cp_collision: coverpoint end_collision {bins collision={1};bins no_collision={0};}
    cp_error: coverpoint {overflow,line_error,stuff_error,align_error} {
      bins none={0};bins overflow_only={4'b1000};bins line_only={4'b0100};
      bins overflow_line={4'b1100};bins overflow_stuff={4'b1010};
      bins overflow_align={4'b1001};bins other=default;
    }
    speed_level: cross cp_speed,cp_level;
    speed_collision: cross cp_speed,cp_collision;
    speed_error: cross cp_speed,cp_error;
  endgroup
  cg_eb coverage=new();

  a_end_collision_pending: assert property (@(posedge clk)
    disable iff (!rst_n)
    (ev_end && in_valid) |=> end_pend)
    else $error("EB_MODEL end-token collision was not retained");

  always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
      expected.delete();
      write_wraps=0;read_wraps=0;collision_count=0;
      last_write_msb=0;last_read_msb=0;
    end else begin
      if(ev_end && in_valid) collision_count++;
      if(level>DEPTH || level!=expected.size())
        $error("EB_MODEL occupancy expected=%0d observed=%0d depth=%0d",
          expected.size(),level,DEPTH);
      if(in_valid && level<DEPTH-1 &&
         (!push || push_ent!=={2'd1,in_eop,in_sop,in_data}))
        $error("EB_MODEL accepted data token mismatch input=%h SOP=%b EOP=%b push=%b entry=%h",
          in_data,in_sop,in_eop,push,push_ent);
      if(in_valid && level>=DEPTH-1 && push)
        $error("EB_MODEL wrote data while reserved end-token space was required");
      if(pop && !sie_clk_en)
        $error("EB_MODEL read occurred without SIE enable");
      if(pop) begin
        if(expected.size()==0)
          $error("EB_MODEL popped an empty buffer");
        else begin
          item=expected.pop_front();
          if(head!==item)
            $error("EB_MODEL token order expected=%h observed=%h",item,head);
          if(item[WIDTH+3:WIDTH+2]==2'd0 &&
             expected.size()<PREFILL && end_cnt==0 && start_ok)
            $error("EB_MODEL start released before prefill");
        end
      end
      if(push) expected.push_back(push_ent);
      if(wr_ptr[$clog2(DEPTH)]!=last_write_msb) begin
        write_wraps++;
        last_write_msb=wr_ptr[$clog2(DEPTH)];
      end
      if(rd_ptr[$clog2(DEPTH)]!=last_read_msb) begin
        read_wraps++;
        last_read_msb=rd_ptr[$clog2(DEPTH)];
      end
      coverage.sample(speed,level,push,pop,write_wraps!=0,read_wraps!=0,
                      ev_end && in_valid,overflow_pending,in_line_err,in_stuff_err,in_align_err);
    end
  end
endmodule
