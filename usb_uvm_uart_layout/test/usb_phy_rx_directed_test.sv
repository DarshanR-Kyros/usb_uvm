// Clean directed RX packet suite through the line peer, CDR, RX controller
// and SIE elastic buffer. Run at USB_SPEED=0 (LS), 1 (FS), or 2 (HS).
class usb_phy_rx_directed_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_rx_directed_test)

  int expected_packets;
  int expected_bytes;
  int bit_period;

  function new(string name="usb_phy_rx_directed_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction

  task send_and_check(string scenario, byte unsigned payload[$],
                      int unsigned se0_bits=2, bit hs_sof_eop=0);
    virtual usb_phy_if #(8) vif=env_cfg.phy_cfg.vif;
    expected_packets++;
    expected_bytes+=payload.size();
    `uvm_info("RX_DIRECTED",$sformatf(
      "START %s speed=%s packet=%0d bytes=%0d EOP_SE0_bits=%0d",
      scenario,env_cfg.speed.name(),expected_packets,payload.size(),se0_bits),UVM_LOW)
    // The peer publishes independent expected bytes before driving SYNC.
    env.usb_ag.send_packet(payload,se0_bits,hs_sof_eop);
    // The peer finishes at the physical EOP. The SIE output can still have
    // queued data, followed by an end-status token and an inactive clock.
    for(int t=0;t<(bit_period*20+512) &&
                  env.scoreboard.rx_eop_count<expected_packets;t++)
      @(posedge vif.clk);
    if (env.scoreboard.rx_eop_count!=expected_packets ||
        env.scoreboard.rx_sop_count!=expected_packets ||
        env.scoreboard.rx_byte_count!=expected_bytes)
      `uvm_error("RX_DIRECTED",$sformatf(
        "%s expected packets/SOP/EOP=%0d bytes=%0d; actual SOP=%0d EOP=%0d bytes=%0d",
        scenario,expected_packets,expected_bytes,env.scoreboard.rx_sop_count,
        env.scoreboard.rx_eop_count,env.scoreboard.rx_byte_count))
    repeat(32) @(posedge vif.clk);
    if(vif.RxActive!==1'b0 || vif.RxError!==1'b0 ||
       vif.rx_eb_overflow!==1'b0 ||
       env.scoreboard.rx_error_count!=0 ||
       env.scoreboard.rx_eb_overflow_count!=0)
      `uvm_error("RX_DIRECTED",$sformatf(
        "%s expected clean packet close; active=%0b error=%0b overflow=%0b",
        scenario,vif.RxActive,vif.RxError,vif.rx_eb_overflow))
    `uvm_info("RX_DIRECTED",$sformatf(
      "DONE %s observed SOP=%0d EOP=%0d bytes=%0d",
      scenario,env.scoreboard.rx_sop_count,env.scoreboard.rx_eop_count,
      env.scoreboard.rx_byte_count),UVM_LOW)
    repeat(bit_period*4) @(posedge vif.clk);
  endtask

  virtual task run_phase(uvm_phase phase);
    byte unsigned bytes[$];
    usb_slave_packet_seq hs_dribble_packet;
    int before_eop, before_bytes;
    phase.raise_objection(this);
    wait(env_cfg.phy_cfg.vif.rst_n===1'b1);
    if(env.usb_ag==null || env.usb_ag.sequencer==null || env.scoreboard==null)
      `uvm_fatal("RX_DIRECTED","RX peer and scoreboard are required")
    bit_period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    expected_packets=0;
    expected_bytes=0;
    env.scoreboard.require_expected_rx=1;
    repeat(bit_period*10) @(posedge env_cfg.phy_cfg.vif.clk);

    begin
      usb_slave_packet_seq empty_frame;
      empty_frame=usb_slave_packet_seq::type_id::create("sync_eop_only");
      empty_frame.packet_speed=env_cfg.speed;
      empty_frame.score_packet=0;
      empty_frame.start(env.usb_ag.sequencer);
      repeat(bit_period*20+512) @(posedge env_cfg.phy_cfg.vif.clk);
      if(env.scoreboard.rx_byte_count || env.scoreboard.rx_sop_count || env.scoreboard.rx_eop_count)
        `uvm_error("RX_EMPTY","SYNC directly followed by EOP produced a byte-qualified transfer")
    end
    for(int length=3;length<=64;length=(length==3 ? 16 : length*4)) begin
      bytes.delete();
      repeat(length) bytes.push_back(byte'($urandom));
      send_and_check($sformatf("length_%0d",length),bytes);
    end
    bytes.delete();
    bytes.push_back(8'h00);
    send_and_check("single byte and both packet markers",bytes);

    bytes.delete(); bytes.push_back(8'h2d); bytes.push_back(8'ha5);
    send_and_check("two bytes, minimum accepted SE0 EOP",bytes,1);

    bytes.delete();
    bytes.push_back(8'hff); bytes.push_back(8'hff);
    bytes.push_back(8'h00); bytes.push_back(8'hff);
    bytes.push_back(8'h2d);
    send_and_check("stuffed zero across payload bytes",bytes);

    bytes.delete();
    bytes.push_back(8'h55); bytes.push_back(8'haa);
    bytes.push_back(8'h55); bytes.push_back(8'haa);
    send_and_check("alternating transitions, maximum accepted SE0 EOP",bytes,3);

    bytes.delete();
    for(int i=0;i<12;i++)
      bytes.push_back(i%3==0 ? 8'h00 : i%3==1 ? 8'hff : 8'h7e);
    send_and_check("twelve bytes and repeated stuffing",bytes);
    if(env_cfg.speed==HS) begin
      bytes.delete(); bytes.push_back(8'h2d); bytes.push_back(8'h00);
      send_and_check("HS SOF forty-symbol EOP",bytes,2,1);
      for(int dribble=0;dribble<=20;dribble+=4) begin
        before_eop=env.scoreboard.rx_eop_count;
        before_bytes=env.scoreboard.rx_byte_count;
        hs_dribble_packet=usb_slave_packet_seq::type_id::create($sformatf("hs_dribble_%0d",dribble));
        hs_dribble_packet.packet_speed=HS;
        hs_dribble_packet.hs_eop_dribble_bits=dribble;
        hs_dribble_packet.payload.push_back(8'h2d);
        hs_dribble_packet.payload.push_back(8'ha5);
        repeat(88) @(posedge env_cfg.phy_cfg.vif.clk);
        hs_dribble_packet.start(env.usb_ag.sequencer);
        for(int t=0;t<512 && env.scoreboard.rx_eop_count==before_eop;t++)
          @(posedge env_cfg.phy_cfg.vif.clk);
        if(env.scoreboard.rx_eop_count!=before_eop+1 || env.scoreboard.rx_byte_count!=before_bytes+2)
          `uvm_error("RX_DIRECTED",$sformatf("HS post-EOP dribble=%0d expected one packet/two bytes; actual packets=%0d bytes=%0d",dribble,env.scoreboard.rx_eop_count-before_eop,env.scoreboard.rx_byte_count-before_bytes))
      end
    end
    phase.drop_objection(this);
  endtask
endclass
