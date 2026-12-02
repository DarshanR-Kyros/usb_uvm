// PHY-20: random speed, packet data, and SIE read stalls.
// Keep packets below the reserved T_END capacity for the no-overflow phase.
class usb_phy_elastic_random_stress_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_elastic_random_stress_test)
  function new(string name="usb_phy_elastic_random_stress_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    virtual usb_phy_if #(8) vif;
    byte unsigned data[$];
    int period,old_eop,old_bytes,old_overflow,max_length;
    int unsigned chosen_speed,length,iterations,settle_cycles;
    bit passed;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    iterations=30;
    void'($value$plusargs("EB_RANDOM_ITERATIONS=%d",iterations));
    if(vif.eb_depth<4)
      `uvm_fatal("PHY20","Elastic buffer must hold a start, data and end token")
    max_length=vif.eb_depth-3;
    env.scoreboard.require_expected_rx=1;
    for(int n=0;n<iterations;n++) begin
      if(!std::randomize(chosen_speed,length,settle_cycles) with {
           chosen_speed inside {[0:2]};
           length inside {[1:max_length]};
           settle_cycles inside {[0:7]};
         }) `uvm_fatal("PHY20","Unable to randomize legal buffer transaction")
      if(vif.tx_valid || vif.RxActive || env_cfg.usb_bfm_cfg.bus_vif.device_oe)
        `uvm_fatal("PHY20","Attempted speed change while interface active")
      @(negedge vif.clk);
      env_cfg.set_speed(speed_t'(chosen_speed));
      vif.usb_speed=speed_t'(chosen_speed);
      period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
      repeat(period*12+88+settle_cycles) @(posedge vif.clk);
      data.delete();
      repeat(length) data.push_back(byte'($urandom));
      old_eop=env.scoreboard.rx_eop_count;
      old_bytes=env.scoreboard.rx_byte_count;
      old_overflow=env.scoreboard.rx_eb_overflow_count;
      @(negedge vif.clk);
      vif.sie_clk_gate=0;
      env.usb_ag.send_packet(data);
      repeat(settle_cycles) @(negedge vif.clk);
      vif.sie_clk_gate=1;
      for(int t=0;t<period*20+512 && env.scoreboard.rx_eop_count==old_eop;t++)
        @(posedge vif.clk);
      repeat(32) @(posedge vif.clk);
      passed=(env.scoreboard.rx_eop_count==old_eop+1 &&
              env.scoreboard.rx_byte_count==old_bytes+length &&
              env.scoreboard.rx_eb_overflow_count==old_overflow &&
              vif.RxActive===1'b0);
      env.coverage.sample_eb_random(env_cfg.speed,length,settle_cycles,passed);
      if(!passed)
        `uvm_error("PHY20",$sformatf("iteration=%0d speed=%s length=%0d expected EOP=1 bytes=%0d overflow=0 active=0; observed EOP=%0d bytes=%0d overflow=%0d active=%b",
          n,env_cfg.speed.name(),length,length,
          env.scoreboard.rx_eop_count-old_eop,
          env.scoreboard.rx_byte_count-old_bytes,
          env.scoreboard.rx_eb_overflow_count-old_overflow,vif.RxActive))
      repeat(period*12+88) @(posedge vif.clk);
    end
    phase.drop_objection(this);
  endtask
endclass
