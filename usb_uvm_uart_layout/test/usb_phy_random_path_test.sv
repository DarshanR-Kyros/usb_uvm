// Reproducible with xrun -seed. Randomize legal packet lengths and data
// patterns, then wait for the physical wire checker and RX scoreboard.
class usb_phy_random_path_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_random_path_test)
  int unsigned packet_count=500;

  function new(string name="usb_phy_random_path_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    usb_directed_tx_seq tx;
    byte unsigned bytes[$];
    int unsigned length,pattern,selected_speed;
    int unsigned before_tx,before_rx,before_rx_bytes;
    int unsigned timeout, counts[3], phase_delay, gap_bits;
    speed_t schedule[$];
    usb_slave_packet_seq peer;
    phase.raise_objection(this);
    wait(env_cfg.phy_cfg.vif.rst_n===1'b1);
    if (env.scoreboard==null || env.tx_wire_checker==null ||
        env.phy_ag.sequencer==null || env.usb_ag.sequencer==null)
      `uvm_fatal("RANDOM_PATH","Scoreboard and both active agents are required")
    env.scoreboard.require_expected_rx=1;
    void'($value$plusargs("RANDOM_PACKETS=%d",packet_count));

    if (!packet_count) `uvm_fatal("RANDOM_PATH","RANDOM_PACKETS per speed must be positive")
    for(int speed=0;speed<3;speed++)
      repeat(packet_count) schedule.push_back(speed_t'(speed));
    schedule.shuffle();
    foreach(schedule[n]) begin
      selected_speed=int'(schedule[n]);
      if (!std::randomize(length,pattern,phase_delay,gap_bits) with {
            length inside {[1:256]}; pattern inside {[0:5]}; phase_delay inside {[0:7]}; gap_bits inside {[12:32]}; })
        `uvm_fatal("RANDOM_PATH","Packet constraint randomization failed")
      if (env_cfg.phy_cfg.vif.tx_valid || env_cfg.phy_cfg.vif.RxActive ||
          env_cfg.usb_bfm_cfg.bus_vif.device_oe)
        `uvm_fatal("RANDOM_PATH","Speed change attempted while active")
      @(negedge env_cfg.phy_cfg.vif.clk);
      env_cfg.set_speed(speed_t'(selected_speed));
      env_cfg.phy_cfg.vif.usb_speed=speed_t'(selected_speed);
      repeat(8+phase_delay) @(posedge env_cfg.phy_cfg.vif.clk);
      bytes.delete();
      for(int i=0;i<length;i++) begin
        case(pattern)
          0: bytes.push_back(8'h00);
          1: bytes.push_back(8'hff);
          2: bytes.push_back(i[0] ? 8'h55 : 8'haa);
          4: bytes.push_back(8'h01 << (i%8));
          5: bytes.push_back(~(8'h01 << (i%8)));
          3: bytes.push_back(byte'($urandom_range(0,255)));
        endcase
      end
      before_tx=env.tx_wire_checker.packets_checked;
      tx=usb_directed_tx_seq::type_id::create($sformatf("random_tx_%0d",n));
      tx.packet_speed=env_cfg.speed;
      tx.is_sof=(env_cfg.speed==HS && $urandom_range(1,0)==1);
      foreach(bytes[i]) tx.bytes.push_back(bytes[i]);
      tx.start(env.phy_ag.sequencer);
      for(timeout=0;timeout<1_000_000 &&
          env.tx_wire_checker.packets_checked==before_tx;timeout++)
        @(posedge env_cfg.phy_cfg.vif.clk);
      if(env.tx_wire_checker.packets_checked!=before_tx+1)
        `uvm_fatal("RANDOM_PATH",$sformatf("TX packet %0d did not reach pins",n))

      begin
        // Separate peer TX after the local TX receiver is re-enabled.
        repeat(env_cfg.usb_bfm_cfg.default_bit_time_cycles*gap_bits)
          @(posedge env_cfg.phy_cfg.vif.clk);
        before_rx=env.scoreboard.rx_eop_count;
        before_rx_bytes=env.scoreboard.rx_byte_count;
        peer=usb_slave_packet_seq::type_id::create($sformatf("peer_%0d",n));
        peer.packet_speed=env_cfg.speed;
        peer.payload=bytes;
        if(env_cfg.speed==HS) begin
          peer.sync_alt_symbols=11+2*$urandom_range(10,0);
          peer.hs_eop_dribble_bits=$urandom_range(20,0);
        end else begin
          peer.phase_offset_cycles=$urandom_range(env_cfg.usb_bfm_cfg.default_bit_time_cycles-1,0);
        end
        peer.start(env.usb_ag.sequencer);
        for(timeout=0;timeout<env_cfg.usb_bfm_cfg.default_bit_time_cycles*20+512 &&
            env.scoreboard.rx_eop_count==before_rx;timeout++)
          @(posedge env_cfg.phy_cfg.vif.clk);
        if(env.scoreboard.rx_eop_count!=before_rx+1 || env.scoreboard.rx_byte_count!=before_rx_bytes+length)
          `uvm_error("RANDOM_PATH",$sformatf("packet=%0d speed=%s expected EOP=1 bytes=%0d observed EOP=%0d bytes=%0d",
            n,env_cfg.speed.name(),bytes.size(),env.scoreboard.rx_eop_count-before_rx,
            env.scoreboard.rx_byte_count-before_rx_bytes))
      end
      repeat(env_cfg.speed==HS ? 88 : 32) @(posedge env_cfg.phy_cfg.vif.clk);
      counts[selected_speed]++;
      `uvm_info("RANDOM_PATH",$sformatf(
        "packet=%0d speed=%s length=%0d pattern=%0d TX checked=%0d RX EOP=%0d",
        n,env_cfg.speed.name(),length,pattern,
        env.tx_wire_checker.packets_checked,env.scoreboard.rx_eop_count),UVM_LOW)
    end
    foreach(counts[s])
      if(counts[s]!=packet_count)
        `uvm_error("RANDOM_QUOTA",$sformatf("speed=%0d expected=%0d generated=%0d",s,packet_count,counts[s]))
    // Let the scoreboard drain its last observed byte before ending.
    repeat(5) @(posedge env_cfg.phy_cfg.vif.clk);
    phase.drop_objection(this);
  endtask
endclass
