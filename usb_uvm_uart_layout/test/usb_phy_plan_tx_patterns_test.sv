// Directed byte patterns selected from PHY plan TC003-008 and TC036.
// The existing peer wire oracle checks every SYNC/data/stuffed/EOP symbol.
class usb_phy_plan_tx_patterns_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_plan_tx_patterns_test)

  function new(string name="usb_phy_plan_tx_patterns_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction

  task send_checked(string label, byte unsigned data[$], bit sof=0);
    usb_directed_tx_seq seq;
    int before_packets, before_bytes;
    before_packets=env.tx_wire_checker.packets_checked;
    before_bytes=env.scoreboard.serial_tx_bytes_checked;
    seq=usb_directed_tx_seq::type_id::create(label);
    seq.packet_speed=env_cfg.speed;
    seq.is_sof=sof;
    foreach(data[i]) seq.bytes.push_back(data[i]);
    seq.start(env.phy_ag.sequencer);
    for(int t=0;t<1_000_000 &&
        (env.tx_wire_checker.packets_checked!=before_packets+1 ||
         env.scoreboard.serial_tx_bytes_checked!=before_bytes+data.size());t++)
      @(posedge env_cfg.phy_cfg.vif.clk);
    if(env.tx_wire_checker.packets_checked!=before_packets+1 ||
       env.scoreboard.serial_tx_bytes_checked!=before_bytes+data.size())
      `uvm_error("TX_PATTERN",$sformatf(
        "%s expected one packet / %0d bytes; observed packets=%0d bytes=%0d",
        label,data.size(),env.tx_wire_checker.packets_checked-before_packets,
        env.scoreboard.serial_tx_bytes_checked-before_bytes))
  endtask

  virtual task run_phase(uvm_phase phase);
    byte unsigned bytes[$];
    byte unsigned choices[14]='{8'h00,8'h01,8'h80,8'ha5,8'hff,
       8'h55,8'haa,8'h0f,8'hf0,8'h1f,8'h3f,8'h7f,8'hfc,8'hfe};
    phase.raise_objection(this);
    wait(env_cfg.phy_cfg.vif.rst_n===1'b1);
    if(env.tx_wire_checker==null || env.scoreboard==null ||
       env.phy_ag.sequencer==null)
      `uvm_fatal("TX_PATTERN","TX agent, scoreboard and wire oracle required")
    foreach(choices[i]) begin
      bytes.delete();bytes.push_back(choices[i]);
      send_checked($sformatf("single_%02h",choices[i]),bytes);
    end
    // Walking 1/0 and runs of 0..8 ones, including both byte polarities.
    for(int bit_index=0;bit_index<8;bit_index++) begin
      bytes.delete();bytes.push_back(byte'(1<<bit_index));
      bytes.push_back(byte'(~(1<<bit_index)));
      send_checked($sformatf("walking_pair_bit_%0d",bit_index),bytes);
    end
    for(int run=0;run<=8;run++) begin
      bytes.delete();
      bytes.push_back(byte'((1<<run)-1));
      bytes.push_back(8'h00);
      send_checked($sformatf("one_run_%0d",run),bytes);
    end
    bytes.delete();bytes.push_back(8'hfc);bytes.push_back(8'hff);
    send_checked("cross_byte_stuff",bytes);
    bytes.delete();repeat(24) bytes.push_back(8'hff);
    send_checked("long_stuff_run",bytes);
    if(env_cfg.speed!=HS) begin
      bytes.delete();bytes.push_back(8'h2d);
      send_checked("FS_LS_ignore_SOF_hint",bytes,1);
    end
    if(env_cfg.speed==HS) begin
      bytes.delete();bytes.push_back(8'ha5);bytes.push_back(8'hff);
      send_checked("hs_sof_eop",bytes,1);
    end
    if(env.tx_wire_checker.stuffed_bits_checked==0)
      `uvm_error("TX_PATTERN","No required stuffed bit observed")
    phase.drop_objection(this);
  endtask
endclass
