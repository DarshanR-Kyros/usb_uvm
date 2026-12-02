// Sweep packet length and peer launch phase while tracking final-byte/end
// collisions. The bound is a coverage target, not a prescribed DUT latency.
class usb_phy_eb_end_collision_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_eb_end_collision_test)
  function new(string name="usb_phy_eb_end_collision_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    usb_slave_packet_seq pkt;
    virtual usb_phy_if #(8) vif;
    int period,phase_count,old_bytes,old_eop,old_collisions;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    phase_count=(env_cfg.speed==HS) ? 8 : period;
    env.scoreboard.require_expected_rx=1;
    old_collisions=vif.eb_end_collisions;
    repeat(period*12+88) @(posedge vif.clk);
    for(int len=1;len<=4 && vif.eb_end_collisions==old_collisions;len++) begin
      for(int offset=0;offset<phase_count && vif.eb_end_collisions==old_collisions;offset++) begin
        pkt=usb_slave_packet_seq::type_id::create($sformatf("collision_%0d_%0d",len,offset));
        pkt.packet_speed=env_cfg.speed;
        if(env_cfg.speed==HS) begin
          pkt.hs_precise_timing=1;
          pkt.hs_phase_fs=offset*260416;
        end else pkt.phase_offset_cycles=offset;
        for(int i=0;i<len;i++) pkt.payload.push_back(byte'(8'h2d+i));
        old_bytes=env.scoreboard.rx_byte_count;
        old_eop=env.scoreboard.rx_eop_count;
        pkt.start(env.usb_ag.sequencer);
        for(int t=0;t<period*25+512 && env.scoreboard.rx_eop_count==old_eop;t++)
          @(posedge vif.clk);
        if(env.scoreboard.rx_eop_count!=old_eop+1 ||
           env.scoreboard.rx_byte_count!=old_bytes+len)
          `uvm_error("PHY12_COLLISION",$sformatf("speed=%s length=%0d offset=%0d expected bytes=%0d EOP=1 observed bytes=%0d EOP=%0d",
            env_cfg.speed.name(),len,offset,len,env.scoreboard.rx_byte_count-old_bytes,
            env.scoreboard.rx_eop_count-old_eop))
        repeat(period*12+88) @(posedge vif.clk);
      end
    end
    if(vif.eb_end_collisions==old_collisions)
      `uvm_error("PHY12_COLLISION","Final-byte/end-token collision coverage target was not reached by the sweep")
    phase.drop_objection(this);
  endtask
endclass
