// PHY-10/26: end a packet four bits into an early, middle, or late byte.
class usb_phy_rx_partial_positions_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_rx_partial_positions_test)
  function new(string name="usb_phy_rx_partial_positions_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    virtual usb_phy_if #(8) vif;
    usb_slave_packet_seq bad;
    byte unsigned data[$],clean[$];
    int positions[3]='{3,11,27};
    int period,old_bytes,old_eop,old_align,old_error,prefix;
    bit done,previous,detector_seen,detected,recovered;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    data.push_back(8'h2d);data.push_back(8'h00);
    data.push_back(8'h55);data.push_back(8'ha5);
    clean.push_back(8'h96);clean.push_back(8'h00);
    repeat(period*12+88) @(posedge vif.clk);
    foreach(positions[k]) begin
      bad=usb_slave_packet_seq::type_id::create($sformatf("truncate_%0d",positions[k]));
      bad.packet_speed=env_cfg.speed;bad.payload=data;bad.score_packet=0;
      bad.truncate_after_bit=positions[k];
      prefix=(positions[k]+1)/8;
      env.scoreboard.require_expected_rx=0;
      env.scoreboard.expect_align_err=1;
      old_bytes=env.scoreboard.rx_byte_count;old_eop=env.scoreboard.rx_eop_count;
      old_align=env.scoreboard.rx_align_error_count;old_error=env.scoreboard.rx_error_count;
      done=0;previous=0;detector_seen=0;
      fork
        begin
          bad.start(env.usb_ag.sequencer);
          repeat(period*25+512) @(posedge vif.clk);
          done=1;
        end
        begin
          while(!done) begin
            @(negedge vif.clk);
            if(vif.rx_internal_eop===1'b1 && !previous) detector_seen=1;
            previous=(vif.rx_internal_eop===1'b1);
          end
        end
      join
      detected=(detector_seen && env.scoreboard.rx_byte_count==old_bytes+prefix &&
                env.scoreboard.rx_eop_count==old_eop+(prefix!=0) &&
                env.scoreboard.rx_align_error_count==old_align+1 &&
                env.scoreboard.rx_error_count==old_error && vif.RxActive===1'b0);
      if(!detected)
        `uvm_error("PHY26_PARTIAL",$sformatf("speed=%s bit=%0d expected prefix=%0d EOP=%0d align=1 error=0 detector=1; actual bytes=%0d EOP=%0d align=%0d error=%0d detector=%b",
          env_cfg.speed.name(),positions[k],prefix,(prefix!=0),
          env.scoreboard.rx_byte_count-old_bytes,env.scoreboard.rx_eop_count-old_eop,
          env.scoreboard.rx_align_error_count-old_align,env.scoreboard.rx_error_count-old_error,detector_seen))
      for(int i=0;i<env.scoreboard.rx_byte_count-old_bytes && i<prefix;i++)
        if(env.scoreboard.rx_byte_history[old_bytes+i]!==data[i])
          `uvm_error("PHY26_PARTIAL",$sformatf("byte=%0d expected=%02h observed=%02h",
            i,data[i],env.scoreboard.rx_byte_history[old_bytes+i]))
      repeat(period*12+88) @(posedge vif.clk);
      env.scoreboard.expect_align_err=0;
      env.scoreboard.require_expected_rx=1;
      old_eop=env.scoreboard.rx_eop_count;old_bytes=env.scoreboard.rx_byte_count;
      env.usb_ag.send_packet(clean);
      for(int t=0;t<period*25+512 && env.scoreboard.rx_eop_count==old_eop;t++) @(posedge vif.clk);
      recovered=(env.scoreboard.rx_eop_count==old_eop+1 &&
                 env.scoreboard.rx_byte_count==old_bytes+clean.size());
      if(!recovered) `uvm_error("PHY26_PARTIAL","Clean packet failed after partial-byte packet")
      env.coverage.sample_fault_matrix(env_cfg.speed,4,k,detected,recovered);
      repeat(period*12+88) @(posedge vif.clk);
    end
    phase.drop_objection(this);
  endtask
endclass
