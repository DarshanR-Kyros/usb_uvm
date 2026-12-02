// PHY-32: stress the byte-stream PHY without inventing PID or CRC values.
class usb_phy_tx_max_length_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_tx_max_length_test)
  function new(string name="usb_phy_tx_max_length_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    usb_directed_tx_seq tx;
    int unsigned size_bytes, before_packets, before_bytes, timeout_limit;
    phase.raise_objection(this);
    wait(env_cfg.phy_cfg.vif.rst_n === 1'b1);
    if(env.tx_wire_checker==null || env.scoreboard==null || env.phy_ag.sequencer==null)
      `uvm_fatal("TX_MAX", "TX agent, wire checker and scoreboard are required")
    // The PHY transports an opaque byte stream. Lengths exercise common
    // USB payload boundaries; packet PID/CRC construction is SIE scope.
    size_bytes = env_cfg.speed == HS ? 1027 : (env_cfg.speed == FS ? 1026 : 11);
    void'($value$plusargs("TX_MAX_BYTES=%d",size_bytes));
    if(size_bytes == 0) `uvm_fatal("TX_MAX", "TX_MAX_BYTES must be nonzero")
    for(int pattern=0;pattern<5;pattern++) begin
      before_packets=env.tx_wire_checker.packets_checked;
      before_bytes=env.scoreboard.serial_tx_bytes_checked;
      tx=usb_directed_tx_seq::type_id::create($sformatf("long_tx_%0d",pattern));
      tx.packet_speed=env_cfg.speed;
      for(int i=0;i<size_bytes;i++) begin
        case(pattern)
          0: tx.bytes.push_back(8'hff);
          1: tx.bytes.push_back(8'h7f);
          2: tx.bytes.push_back(8'h00);
          3: tx.bytes.push_back(i%2 ? 8'h55 : 8'haa);
          4: tx.bytes.push_back(byte'($urandom_range(0,255)));
        endcase
      end
      `uvm_info("TX_MAX",$sformatf("speed=%s pattern=%0d expected bytes=%0d",env_cfg.speed.name(),pattern,size_bytes),UVM_LOW)
      tx.start(env.phy_ag.sequencer);
      timeout_limit=(size_bytes*12+64)*env_cfg.usb_bfm_cfg.default_bit_time_cycles+1024;
      for(int unsigned t=0;t<timeout_limit &&
          (env.tx_wire_checker.packets_checked<before_packets+1 ||
           env.scoreboard.serial_tx_bytes_checked<before_bytes+size_bytes);t++)
        @(posedge env_cfg.phy_cfg.vif.clk);
      if(env.tx_wire_checker.packets_checked!=before_packets+1 ||
         env.scoreboard.serial_tx_bytes_checked!=before_bytes+size_bytes)
        `uvm_error("TX_MAX",$sformatf("pattern=%0d expected packet=1 bytes=%0d; observed packet=%0d bytes=%0d",
          pattern,size_bytes,env.tx_wire_checker.packets_checked-before_packets,
          env.scoreboard.serial_tx_bytes_checked-before_bytes))
    end
    phase.drop_objection(this);
  endtask
endclass
