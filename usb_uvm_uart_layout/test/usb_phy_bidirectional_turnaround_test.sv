// PHY-31: exercise both ownership transitions with several requested gaps.
// USB protocol policy and exact interface-owned turnaround limits are external.
class usb_phy_bidirectional_turnaround_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_bidirectional_turnaround_test)
  function new(string name="usb_phy_bidirectional_turnaround_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    virtual usb_phy_if #(8) vif;
    usb_directed_tx_seq tx;
    usb_slave_response_seq reply;
    byte unsigned receive_bytes[$];
    int period,old_eop,old_bytes,old_packets,old_tx_bytes,gap_bits,actual_gap;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    env.scoreboard.require_expected_rx=1;
    vif.usb_turnaround_check_enable=1;
    receive_bytes.push_back(8'h2d);
    receive_bytes.push_back(8'ha5);
    repeat(period*12+88) @(posedge vif.clk);
    for(int trial=0;trial<3;trial++) begin
      gap_bits=(env_cfg.speed==HS) ? 8+trial*8 : 2+trial;
      old_eop=env.scoreboard.rx_eop_count;
      old_bytes=env.scoreboard.rx_byte_count;
      old_packets=env.tx_wire_checker.packets_checked;
      old_tx_bytes=env.scoreboard.serial_tx_bytes_checked;
      tx=usb_directed_tx_seq::type_id::create($sformatf("request_%0d",trial));
      tx.packet_speed=env_cfg.speed;
      tx.bytes.push_back(8'h55);
      reply=usb_slave_response_seq::type_id::create($sformatf("response_%0d",trial));
      reply.packet_speed=env_cfg.speed;
      reply.turnaround_bits=gap_bits;
      reply.response_bytes=receive_bytes;
      actual_gap=-1;
      fork
        reply.start(env.usb_ag.sequencer);
        tx.start(env.phy_ag.sequencer);
        begin
          bit saw_tx,saw_release;
          int idle_cycles;
          saw_tx=0;saw_release=0;idle_cycles=0;
          for(int t=0;t<1000000;t++) begin
            @(env_cfg.usb_bfm_cfg.bus_vif.cb_mon);
            if(env_cfg.usb_bfm_cfg.bus_vif.cb_mon.phy_tx_valid) saw_tx=1;
            if(saw_tx && !env_cfg.usb_bfm_cfg.bus_vif.cb_mon.phy_tx_valid)
              saw_release=1;
            if(saw_release && env_cfg.usb_bfm_cfg.bus_vif.cb_mon.device_oe) begin
              actual_gap=idle_cycles;
              break;
            end
            if(saw_release) idle_cycles++;
          end
        end
      join
      if(actual_gap<gap_bits*period-1)
        `uvm_error("PHY31_TURN",$sformatf("TX-to-peer gap expected at least %0d clocks, observed %0d",
          gap_bits*period-1,actual_gap))
      else
        `uvm_info("PHY31_TURN",$sformatf("TX-to-peer requested gap=%0d bits, observed idle=%0d clocks",gap_bits,actual_gap),UVM_LOW)
      for(int t=0;t<period*25+512 && env.scoreboard.rx_eop_count==old_eop;t++)
        @(posedge vif.clk);
      if(env.scoreboard.rx_eop_count!=old_eop+1 ||
         env.scoreboard.rx_byte_count!=old_bytes+receive_bytes.size())
        `uvm_error("PHY31_TURN",$sformatf("speed=%s requested gap=%0d bits expected RX bytes=%0d EOP=1 observed bytes=%0d EOP=%0d",
          env_cfg.speed.name(),gap_bits,receive_bytes.size(),
          env.scoreboard.rx_byte_count-old_bytes,env.scoreboard.rx_eop_count-old_eop))
      if(env.tx_wire_checker.packets_checked!=old_packets+1 ||
         env.scoreboard.serial_tx_bytes_checked!=old_tx_bytes+1)
        `uvm_error("PHY31_TURN","DUT request failed TX wire or byte check")
      // Reverse direction after the peer's EOP and the chosen idle interval.
      repeat(gap_bits*period+88) @(posedge vif.clk);
      old_packets=env.tx_wire_checker.packets_checked;
      old_tx_bytes=env.scoreboard.serial_tx_bytes_checked;
      tx=usb_directed_tx_seq::type_id::create($sformatf("reverse_%0d",trial));
      tx.packet_speed=env_cfg.speed;
      tx.bytes.push_back(8'h96);tx.bytes.push_back(8'h00);
      tx.start(env.phy_ag.sequencer);
      for(int t=0;t<period*20+512 &&
          (env.tx_wire_checker.packets_checked==old_packets ||
           env.scoreboard.serial_tx_bytes_checked<old_tx_bytes+2);t++)
        @(posedge vif.clk);
      if(env.tx_wire_checker.packets_checked!=old_packets+1 ||
         env.scoreboard.serial_tx_bytes_checked!=old_tx_bytes+2)
        `uvm_error("PHY31_TURN","DUT TX after peer traffic failed TX wire or byte check")
      env.coverage.sample_turnaround(env_cfg.speed,gap_bits);
      repeat(period*12+88) @(posedge vif.clk);
    end
    vif.usb_turnaround_check_enable=0;
    phase.drop_objection(this);
  endtask
endclass
