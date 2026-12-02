// PHY-12/13: fill through the last data slot, drain, and repeat to wrap.
class usb_phy_elastic_boundary_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_elastic_boundary_test)
  function new(string name="usb_phy_elastic_boundary_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    virtual usb_phy_if #(8) vif;
    byte unsigned data[$];
    int period,old_bytes,old_eop,old_overflow,length;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    env.scoreboard.require_expected_rx=1;
    if(vif.eb_depth<4) `uvm_fatal("PHY12","DEPTH must be at least four")
    repeat(period*12+88) @(posedge vif.clk);
    for(int trial=0;trial<6;trial++) begin
      length=(trial%2==0) ? vif.eb_depth-3 : vif.eb_depth-2;
      data.delete();
      for(int i=0;i<length;i++) data.push_back(byte'(i+trial));
      old_bytes=env.scoreboard.rx_byte_count;
      old_eop=env.scoreboard.rx_eop_count;
      old_overflow=env.scoreboard.rx_eb_overflow_count;
      @(negedge vif.clk);
      vif.sie_clk_gate=0;
      env.usb_ag.send_packet(data);
      repeat(8) @(negedge vif.clk);
      vif.sie_clk_gate=1;
      for(int t=0;t<period*25+1024 && env.scoreboard.rx_eop_count==old_eop;t++)
        @(posedge vif.clk);
      repeat(32) @(posedge vif.clk);
      if(env.scoreboard.rx_eop_count!=old_eop+1 ||
         env.scoreboard.rx_byte_count!=old_bytes+length ||
         env.scoreboard.rx_eb_overflow_count!=old_overflow ||
         vif.RxActive!==1'b0)
        `uvm_error("PHY12_BOUNDARY",$sformatf(
          "trial=%0d speed=%s depth=%0d length=%0d expected bytes=%0d EOP=1 overflow=0 idle=1 observed bytes=%0d EOP=%0d overflow=%0d active=%b",
          trial,env_cfg.speed.name(),vif.eb_depth,length,length,
          env.scoreboard.rx_byte_count-old_bytes,env.scoreboard.rx_eop_count-old_eop,
          env.scoreboard.rx_eb_overflow_count-old_overflow,vif.RxActive))
      repeat(period*12+88) @(posedge vif.clk);
    end
    if(vif.eb_write_wraps<1 || vif.eb_read_wraps<1)
      `uvm_error("PHY12_BOUNDARY",$sformatf("Expected read and write pointer wrap, observed write=%0d read=%0d",vif.eb_write_wraps,vif.eb_read_wraps))
    phase.drop_objection(this);
  endtask
endclass
