// PHY-09, PHY-18 and PHY-27: inject SE1 after every byte position.
// Delivered bytes from the damaged packet must form an unmodified prefix.
class usb_phy_rx_line_positions_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_rx_line_positions_test)
  function new(string name="usb_phy_rx_line_positions_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    usb_slave_packet_seq damaged;
    byte unsigned payload[$],clean[$];
    virtual usb_phy_if #(8) vif;
    int period,old_line,old_rxerror,old_byte,old_eop;
    bit detected,recovered;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    payload.push_back(8'h2d);
    payload.push_back(8'h00);
    payload.push_back(8'h55);
    payload.push_back(8'ha5);
    clean.push_back(8'h96);
    clean.push_back(8'h3c);
    repeat(period*12+88) @(posedge vif.clk);
    for(int position=0;position<payload.size();position++) begin
      damaged=usb_slave_packet_seq::type_id::create($sformatf("se1_after_%0d",position));
      damaged.packet_speed=env_cfg.speed;
      damaged.score_packet=0;
      damaged.inject_se1=1;
      damaged.inject_se1_after_byte=position;
      damaged.payload=payload;
      env.scoreboard.require_expected_rx=0;
      env.scoreboard.expect_rx_error=1;
      env.scoreboard.expect_line_err=1;
      old_line=env.scoreboard.rx_line_error_count;
      old_rxerror=env.scoreboard.rx_error_count;
      old_byte=env.scoreboard.rx_byte_count;
      damaged.start(env.usb_ag.sequencer);
      repeat(period*30+512) @(posedge vif.clk);
      detected=(env.scoreboard.rx_line_error_count==old_line+1 &&
                env.scoreboard.rx_error_count==old_rxerror+1);
      if(!detected)
        `uvm_error("PHY27_LINE",$sformatf("speed=%s SE1 after byte=%0d expected one line error and one RxError, observed %0d and %0d",
          env_cfg.speed.name(),position,env.scoreboard.rx_line_error_count-old_line,
          env.scoreboard.rx_error_count-old_rxerror))
      if(env.scoreboard.rx_byte_count-old_byte>position+1)
        `uvm_error("PHY27_LINE",$sformatf("speed=%s SE1 after byte=%0d delivered %0d bytes past the valid prefix",
          env_cfg.speed.name(),position,env.scoreboard.rx_byte_count-old_byte))
      for(int i=old_byte;i<env.scoreboard.rx_byte_count;i++) begin
        if(i-old_byte < payload.size()) begin
          if(env.scoreboard.rx_byte_history[i]!==payload[i-old_byte])
            `uvm_error("PHY27_LINE",$sformatf("speed=%s offset=%0d expected %02h observed %02h",
              env_cfg.speed.name(),i-old_byte,payload[i-old_byte],env.scoreboard.rx_byte_history[i]))
        end
      end
      repeat(period*12+88) @(posedge vif.clk);
      env.scoreboard.expect_line_err=0;
      env.scoreboard.expect_rx_error=0;
      env.scoreboard.require_expected_rx=1;
      old_byte=env.scoreboard.rx_byte_count;
      old_eop=env.scoreboard.rx_eop_count;
      env.usb_ag.send_packet(clean);
      for(int t=0;t<period*25+512 && env.scoreboard.rx_eop_count==old_eop;t++)
        @(posedge vif.clk);
      recovered=(env.scoreboard.rx_eop_count==old_eop+1 &&
                 env.scoreboard.rx_byte_count==old_byte+clean.size());
      if(!recovered)
        `uvm_error("PHY27_RECOVERY",$sformatf("speed=%s SE1 after byte=%0d expected 2-byte clean packet, got bytes=%0d EOP=%0d",
          env_cfg.speed.name(),position,env.scoreboard.rx_byte_count-old_byte,
          env.scoreboard.rx_eop_count-old_eop))
      env.coverage.sample_fault_position(env_cfg.speed,position,detected,recovered);
      repeat(period*12+88) @(posedge vif.clk);
    end
    phase.drop_objection(this);
  endtask
endclass
