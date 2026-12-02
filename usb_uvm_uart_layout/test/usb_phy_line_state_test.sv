// USB_PHY_TC021: receiver sample -> SIE LineState integration.
// The CDR outputs are guaranteed only with recovered_bit_clk; no assertion
// requires an unsampled static bus level to propagate to LineState.
class usb_phy_line_state_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_line_state_test)
  function new(string name="usb_phy_line_state_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    usb_slave_packet_seq packet;
    virtual usb_phy_if #(8) vif;
    virtual usb_bus_if bus_vif;
    bit done,sample_en,sie_en,peer_owns;
    logic [1:0] source_line,recovered_before;
    int j_samples,k_samples,se0_samples,se1_samples,register_checks;
    int old_eop,old_bytes,period;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    bus_vif=env_cfg.usb_bfm_cfg.bus_vif;
    wait(vif.rst_n===1'b1);
    if(env.usb_ag==null || env.usb_ag.sequencer==null || env.scoreboard==null)
      `uvm_fatal("LINE_STATE","Peer and RX scoreboard required")
    period=(env_cfg.speed==LS)?320:(env_cfg.speed==FS)?40:1;
    env.scoreboard.require_expected_rx=1;
    repeat(10*period) @(posedge vif.clk);
    packet=usb_slave_packet_seq::type_id::create("line_state_packet");
    packet.packet_speed=env_cfg.speed;
    packet.payload.push_back(8'h2d);
    packet.payload.push_back(8'h55);
    packet.payload.push_back(8'h00);
    old_eop=env.scoreboard.rx_eop_count;
    old_bytes=env.scoreboard.rx_byte_count;
    j_samples=0;k_samples=0;se0_samples=0;se1_samples=0;
    register_checks=0;done=0;
    fork
      begin packet.start(env.usb_ag.sequencer);done=1;end
      begin
        while(!done) begin
          @(posedge vif.clk);
          source_line={bus_vif.bus_dp,bus_vif.bus_dm};
          peer_owns=(bus_vif.device_oe===1'b1);
          recovered_before={vif.cdr_dp_out,vif.cdr_dm_out};
          sample_en=vif.cdr_recovered_bit_clk;
          sie_en=vif.sie_clk_en;
          @(negedge vif.clk);
          if(sample_en && peer_owns) begin
            if({vif.cdr_dp_out,vif.cdr_dm_out}!==source_line)
              `uvm_error("LINE_STATE",$sformatf(
                "USB_PHY_TC021 sampled CDR pins=%b expected external {DP,DM}=%b at speed=%s",
                {vif.cdr_dp_out,vif.cdr_dm_out},source_line,env_cfg.speed.name()))
            case(source_line)
              2'b00:se0_samples++;
              2'b11:se1_samples++;
              2'b01:if(env_cfg.speed==LS) j_samples++; else k_samples++;
              2'b10:if(env_cfg.speed==LS) k_samples++; else j_samples++;
            endcase
          end
          // At the SIE enable edge, the elastic buffer stores the previous
          // recovered line value. Compare after the nonblocking update.
          if(sie_en) begin
            register_checks++;
            if(vif.LineState!==recovered_before)
              `uvm_error("LINE_STATE",$sformatf(
                "USB_PHY_TC021 SIE LineState=%b expected sampled CDR {DP,DM}=%b at speed=%s",
                vif.LineState,recovered_before,env_cfg.speed.name()))
          end
        end
      end
    join
    for(int t=0;t<20*period && env.scoreboard.rx_eop_count==old_eop;t++)
      @(posedge vif.clk);
    if(env.scoreboard.rx_eop_count!=old_eop+1 ||
       env.scoreboard.rx_byte_count!=old_bytes+3 ||
       j_samples==0 || k_samples==0 || register_checks==0)
      `uvm_error("LINE_STATE",$sformatf(
        "USB_PHY_TC021 expected one 3-byte RX packet and sampled J/K/SIE register; actual EOP=%0d bytes=%0d J=%0d K=%0d SE0=%0d SE1=%0d SIE_checks=%0d speed=%s",
        env.scoreboard.rx_eop_count-old_eop,
        env.scoreboard.rx_byte_count-old_bytes,j_samples,k_samples,
        se0_samples,se1_samples,register_checks,env_cfg.speed.name()))
    `uvm_info("LINE_STATE",$sformatf(
      "Sampled speed=%s J=%0d K=%0d SE0=%0d SE1=%0d SIE register checks=%0d",
      env_cfg.speed.name(),j_samples,k_samples,se0_samples,se1_samples,
      register_checks),UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass
