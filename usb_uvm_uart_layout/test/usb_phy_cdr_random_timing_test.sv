// PHY-06/19 randomized receiver timing and speed selection.
// Sub-clock HS timing requires a separate time-based pin driver.
class usb_phy_cdr_random_timing_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_cdr_random_timing_test)
  function new(string name="usb_phy_cdr_random_timing_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    virtual usb_phy_if #(8) vif;
    usb_slave_packet_seq pkt;
    int count,period,old_byte,old_eop;
    int unsigned speed_value,phase_value,jitter_value;
    int signed ppm_value;
    int unsigned hs_phase_fs,hs_jitter_fs;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    count=30;
    void'($value$plusargs("CDR_RANDOM_PACKETS=%d",count));
    env.scoreboard.require_expected_rx=1;
    for(int n=0;n<count;n++) begin
      if(!std::randomize(speed_value) with {speed_value inside {[0:2]};})
        `uvm_fatal("PHY19","Speed randomization failed")
      if(vif.tx_valid || vif.RxActive || env_cfg.usb_bfm_cfg.bus_vif.device_oe)
        `uvm_fatal("PHY19","Speed change attempted before bus quiescence")
      @(negedge vif.clk);
      env_cfg.set_speed(speed_t'(speed_value));
      vif.usb_speed=speed_t'(speed_value);
      period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
      if(env_cfg.speed==HS) begin
        phase_value=0; jitter_value=0;
        if(!std::randomize(hs_phase_fs,hs_jitter_fs,ppm_value) with {
          hs_phase_fs inside {[0:2083332]};
          hs_jitter_fs inside {[0:5000]};
          ppm_value inside {[-400:400]};
        }) `uvm_fatal("PHY19","HS timing randomization failed")
      end else begin
        if(!std::randomize(phase_value,jitter_value,ppm_value) with {
          phase_value < period;
          jitter_value inside {[0:1]};
          ppm_value inside {[-500:500]};
        }) `uvm_fatal("PHY19","Timing randomization failed")
      end
      repeat(period*12+88) @(posedge vif.clk);
      pkt=usb_slave_packet_seq::type_id::create($sformatf("cdr_random_%0d",n));
      pkt.packet_speed=env_cfg.speed;
      pkt.phase_offset_cycles=phase_value;
      pkt.jitter_cycles=jitter_value;
      if(env_cfg.speed==HS) begin
        pkt.hs_precise_timing=1;
        pkt.hs_phase_fs=hs_phase_fs;
        pkt.hs_jitter_fs=hs_jitter_fs;
        pkt.hs_rate_ppm=ppm_value;
      end else pkt.bit_rate_ppm=ppm_value;
      repeat(12) pkt.payload.push_back(byte'($urandom));
      old_byte=env.scoreboard.rx_byte_count;
      old_eop=env.scoreboard.rx_eop_count;
      env.coverage.sample_cdr_stim(env_cfg.speed,
        env_cfg.speed==HS ? hs_phase_fs : phase_value,ppm_value,
        env_cfg.speed==HS ? int'(hs_jitter_fs!=0) : jitter_value);
      pkt.start(env.usb_ag.sequencer);
      for(int t=0;t<period*25+512 && env.scoreboard.rx_eop_count==old_eop;t++)
        @(posedge vif.clk);
      if(env.scoreboard.rx_eop_count!=old_eop+1 ||
         env.scoreboard.rx_byte_count!=old_byte+pkt.payload.size())
        `uvm_error("PHY19",$sformatf("iteration=%0d speed=%s phase=%0d ppm=%0d jitter=%0d expected bytes=%0d EOP=1 actual bytes=%0d EOP=%0d",
          n,env_cfg.speed.name(),phase_value,ppm_value,jitter_value,pkt.payload.size(),
          env.scoreboard.rx_byte_count-old_byte,env.scoreboard.rx_eop_count-old_eop))
      repeat(period*12+88) @(posedge vif.clk);
    end
    phase.drop_objection(this);
  endtask
endclass
