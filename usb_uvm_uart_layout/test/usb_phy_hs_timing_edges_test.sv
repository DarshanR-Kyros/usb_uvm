// PHY-06/19 HS sub-clock launch phase, rate and edge-jitter stress.
class usb_phy_hs_timing_edges_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_hs_timing_edges_test)
  function new(string name="usb_phy_hs_timing_edges_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    usb_slave_packet_seq pkt;
    virtual usb_phy_if #(8) vif;
    int old_bytes,old_eop;
    int ppm_values[3]='{-500,0,500};
    int phase_values[3]='{0,520833,1041666};
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    if(env_cfg.speed!=HS)
      `uvm_fatal("PHY19_HS","This HS edge-timing case requires USB_SPEED=2")
    env.scoreboard.require_expected_rx=1;
    foreach(phase_values[p]) foreach(ppm_values[r]) begin
      for(int jitter_index=0;jitter_index<2;jitter_index++) begin
        pkt=usb_slave_packet_seq::type_id::create($sformatf("hs_timing_%0d_%0d_%0d",p,r,jitter_index));
        pkt.packet_speed=HS;
        pkt.hs_precise_timing=1;
        pkt.hs_phase_fs=phase_values[p];
        pkt.hs_rate_ppm=ppm_values[r];
        pkt.hs_jitter_fs=jitter_index*5000;
        pkt.payload.push_back(8'h2d);pkt.payload.push_back(8'hff);
        pkt.payload.push_back(8'h00);pkt.payload.push_back(8'ha5);
        repeat(88) @(posedge vif.clk);
        old_bytes=env.scoreboard.rx_byte_count;
        old_eop=env.scoreboard.rx_eop_count;
        env.coverage.sample_cdr_stim(HS,phase_values[p],ppm_values[r],jitter_index);
        pkt.start(env.usb_ag.sequencer);
        for(int t=0;t<512 && env.scoreboard.rx_eop_count==old_eop;t++)
          @(posedge vif.clk);
        if(env.scoreboard.rx_eop_count!=old_eop+1 ||
           env.scoreboard.rx_byte_count!=old_bytes+pkt.payload.size())
          `uvm_error("PHY19_HS",$sformatf(
            "phase=%0d fs rate=%0d ppm jitter=%0d fs expected bytes=%0d EOP=1 observed bytes=%0d EOP=%0d",
            phase_values[p],ppm_values[r],jitter_index*5000,pkt.payload.size(),
            env.scoreboard.rx_byte_count-old_bytes,env.scoreboard.rx_eop_count-old_eop))
      end
    end
    phase.drop_objection(this);
  endtask
endclass
