// PHY-27: SE1 at early, middle, and late payload-bit positions.
class usb_phy_rx_line_bit_positions_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_rx_line_bit_positions_test)
  function new(string name="usb_phy_rx_line_bit_positions_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    virtual usb_phy_if #(8) vif;
    usb_slave_packet_seq bad;
    byte unsigned data[$],clean[$];
    int positions[3]='{0,11,31};
    int period,old_line,old_error,old_bytes,old_eop,prefix;
    bit detected,recovered;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    data.push_back(8'h2d);data.push_back(8'h00);data.push_back(8'h55);
    data.push_back(8'ha5);data.push_back(8'h3c);
    clean.push_back(8'h96);clean.push_back(8'h00);
    repeat(period*12+88) @(posedge vif.clk);
    foreach(positions[k]) begin
      bad=usb_slave_packet_seq::type_id::create($sformatf("bit_%0d",positions[k]));
      bad.packet_speed=env_cfg.speed;
      bad.payload=data;bad.score_packet=0;
      bad.inject_se1=1;bad.inject_se1_after_bit=positions[k];
      prefix=(positions[k]+1)/8;
      env.scoreboard.require_expected_rx=0;
      env.scoreboard.expect_line_err=1;env.scoreboard.expect_rx_error=1;
      old_line=env.scoreboard.rx_line_error_count;
      old_error=env.scoreboard.rx_error_count;
      old_bytes=env.scoreboard.rx_byte_count;
      bad.start(env.usb_ag.sequencer);
      repeat(period*30+512) @(posedge vif.clk);
      detected=(env.scoreboard.rx_line_error_count==old_line+1 &&
                env.scoreboard.rx_error_count==old_error+1);
      if(!detected)
        `uvm_error("PHY27_BIT",$sformatf("speed=%s bit=%0d expected line/RxError=1/1 observed=%0d/%0d",
          env_cfg.speed.name(),positions[k],env.scoreboard.rx_line_error_count-old_line,
          env.scoreboard.rx_error_count-old_error))
      if(env.scoreboard.rx_byte_count-old_bytes>prefix)
        `uvm_error("PHY27_BIT",$sformatf("bit=%0d allowed complete prefix=%0d observed=%0d",
          positions[k],prefix,env.scoreboard.rx_byte_count-old_bytes))
      for(int i=0;i<env.scoreboard.rx_byte_count-old_bytes && i<prefix;i++)
        if(env.scoreboard.rx_byte_history[old_bytes+i]!==data[i])
          `uvm_error("PHY27_BIT",$sformatf("bit=%0d byte=%0d expected=%02h observed=%02h",
            positions[k],i,data[i],env.scoreboard.rx_byte_history[old_bytes+i]))
      repeat(period*12+88) @(posedge vif.clk);
      env.scoreboard.expect_line_err=0;env.scoreboard.expect_rx_error=0;
      env.scoreboard.require_expected_rx=1;
      old_eop=env.scoreboard.rx_eop_count;old_bytes=env.scoreboard.rx_byte_count;
      env.usb_ag.send_packet(clean);
      for(int t=0;t<period*25+512 && env.scoreboard.rx_eop_count==old_eop;t++)
        @(posedge vif.clk);
      recovered=(env.scoreboard.rx_eop_count==old_eop+1 &&
                 env.scoreboard.rx_byte_count==old_bytes+clean.size());
      if(!recovered)
        `uvm_error("PHY27_BIT",$sformatf("speed=%s bit=%0d clean recovery failed",env_cfg.speed.name(),positions[k]))
      env.coverage.sample_fault_matrix(env_cfg.speed,0,k,detected,recovered);
      repeat(period*12+88) @(posedge vif.clk);
    end
    phase.drop_objection(this);
  endtask
endclass
