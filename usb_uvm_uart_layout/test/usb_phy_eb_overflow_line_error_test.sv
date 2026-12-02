// PHY-13/28: preserve an RX line error when overflow occurs in the same packet.
class usb_phy_eb_overflow_line_error_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_eb_overflow_line_error_test)
  function new(string name="usb_phy_eb_overflow_line_error_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    virtual usb_phy_if #(8) vif;
    usb_slave_packet_seq bad;
    byte unsigned recovery[$];
    int period,old_overflow,old_line,old_error,old_eop,old_bytes;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    repeat(period*12+88) @(posedge vif.clk);
    bad=usb_slave_packet_seq::type_id::create("overflow_and_se1");
    bad.packet_speed=env_cfg.speed;
    bad.score_packet=0;
    repeat(vif.eb_depth+4) bad.payload.push_back(8'h2d);
    bad.inject_se1=1;
    bad.inject_se1_after_byte=bad.payload.size()-1;
    old_overflow=env.scoreboard.rx_eb_overflow_count;
    old_line=env.scoreboard.rx_line_error_count;
    old_error=env.scoreboard.rx_error_count;
    env.scoreboard.require_expected_rx=0;
    env.scoreboard.expect_line_err=1;
    env.scoreboard.expect_rx_error=1;
    @(negedge vif.clk); vif.sie_clk_gate=0;
    bad.start(env.usb_ag.sequencer);
    @(negedge vif.clk); vif.sie_clk_gate=1;
    for(int t=0;t<period*30+1024 &&
        (env.scoreboard.rx_eb_overflow_count==old_overflow ||
         env.scoreboard.rx_line_error_count==old_line);t++)
      @(posedge vif.clk);
    if(env.scoreboard.rx_eb_overflow_count!=old_overflow+1 ||
       env.scoreboard.rx_line_error_count!=old_line+1 ||
       env.scoreboard.rx_error_count!=old_error+1)
      `uvm_error("PHY28_COMBINED",$sformatf(
        "speed=%s expected overflow/line/RxError=1/1/1 observed=%0d/%0d/%0d",
        env_cfg.speed.name(),env.scoreboard.rx_eb_overflow_count-old_overflow,
        env.scoreboard.rx_line_error_count-old_line,
        env.scoreboard.rx_error_count-old_error))
    repeat(period*12+88) @(posedge vif.clk);
    env.scoreboard.expect_line_err=0;
    env.scoreboard.expect_rx_error=0;
    env.scoreboard.require_expected_rx=1;
    old_eop=env.scoreboard.rx_eop_count;
    old_bytes=env.scoreboard.rx_byte_count;
    recovery.push_back(8'h2d);recovery.push_back(8'ha5);
    env.usb_ag.send_packet(recovery);
    for(int t=0;t<period*25+512 && env.scoreboard.rx_eop_count==old_eop;t++)
      @(posedge vif.clk);
    if(env.scoreboard.rx_eop_count!=old_eop+1 ||
       env.scoreboard.rx_byte_count!=old_bytes+recovery.size())
      `uvm_error("PHY28_COMBINED","Clean packet did not recover after combined error")
    phase.drop_objection(this);
  endtask
endclass
