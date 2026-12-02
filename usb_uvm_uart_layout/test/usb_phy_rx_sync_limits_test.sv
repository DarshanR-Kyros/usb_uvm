// FS/LS nominal, extra-pair and maximum-tolerated alternating SYNC limits.
class usb_phy_rx_sync_limits_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_rx_sync_limits_test)
  function new(string name="usb_phy_rx_sync_limits_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    usb_slave_packet_seq pkt;
    int alt[3]='{7,9,15};
    int old_eop, old_bytes, old_sync;
    int period;
    phase.raise_objection(this);
    wait(env_cfg.phy_cfg.vif.rst_n===1'b1);
    if (env_cfg.speed==HS)
      `uvm_fatal("SYNC_LIMIT","Use LS/FS; HS RX requirements use usb_phy_hs_rx_required_test")
    env.scoreboard.require_expected_rx=1;
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    repeat(period*10) @(posedge env_cfg.phy_cfg.vif.clk);
    foreach(alt[i]) begin
      old_eop=env.scoreboard.rx_eop_count;
      old_bytes=env.scoreboard.rx_byte_count;
      old_sync=env.scoreboard.rx_sync_error_count;
      pkt=usb_slave_packet_seq::type_id::create($sformatf("sync_alt_%0d",alt[i]));
      pkt.packet_speed=env_cfg.speed;
      pkt.sync_alt_symbols=alt[i];
      pkt.payload.push_back(8'h2d);
      pkt.payload.push_back(8'h00);
      pkt.start(env.usb_ag.sequencer);
      for(int t=0;t<period*20 && env.scoreboard.rx_eop_count==old_eop;t++)
        @(posedge env_cfg.phy_cfg.vif.clk);
      if(env.scoreboard.rx_eop_count!=old_eop+1 ||
         env.scoreboard.rx_byte_count!=old_bytes+2 ||
         env.scoreboard.rx_sync_error_count!=old_sync)
        `uvm_error("SYNC_LIMIT",$sformatf(
          "alternating symbols=%0d expected one clean [2D 00] RX packet; observed EOP delta=%0d bytes delta=%0d sync errors delta=%0d",
          alt[i],env.scoreboard.rx_eop_count-old_eop,
          env.scoreboard.rx_byte_count-old_bytes,
          env.scoreboard.rx_sync_error_count-old_sync))
      repeat(period*10) @(posedge env_cfg.phy_cfg.vif.clk);
    end
    phase.drop_objection(this);
  endtask
endclass
