// Require an externally driven HS packet to reach the SIE RX output.
// The supplied CDR explicitly disables HS, so this test is expected to
// expose an RTL/integration failure until an HS receive source is connected.
class usb_phy_hs_rx_required_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_hs_rx_required_test)

  function new(string name="usb_phy_hs_rx_required_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction

  task send_and_require(string label, byte unsigned data[$], bit sof_eop=0);
    int before_bytes, before_eop, seen;
    before_bytes=env.scoreboard.rx_byte_count;
    before_eop=env.scoreboard.rx_eop_count;
    // The peer independently publishes the expected bytes before driving
    // the HS SYNC symbols; score_hs_rx must remain enabled.
    env.usb_ag.send_hs_line_packet(data,sof_eop);
    // Covers PHY pipeline/elastic-buffer delay without demanding a fixed
    // one-cycle latency. This is a bounded functional window, not a USB
    // electrical timing-compliance claim.
    for (int t=0;t<512 && env.scoreboard.rx_eop_count==before_eop;t++)
      @(posedge env_cfg.phy_cfg.vif.clk);
    seen=env.scoreboard.rx_byte_count-before_bytes;
    if (env.scoreboard.rx_eop_count!=before_eop+1 || seen!=data.size())
      `uvm_error("HS_RX_REQUIRED",$sformatf(
        "%s: expected HS RX packet with %0d bytes and one EOP; observed %0d bytes and %0d EOP after 512 clocks; recovered_bit_clk may be absent",
        label,data.size(),seen,env.scoreboard.rx_eop_count-before_eop))
  endtask

  virtual task run_phase(uvm_phase phase);
    byte unsigned bytes[$];
    phase.raise_objection(this);
    wait(env_cfg.phy_cfg.vif.rst_n===1'b1);
    if (env_cfg.speed!=HS)
      `uvm_fatal("HS_RX_REQUIRED","Use USB_SPEED=2")
    if (env.usb_ag==null || env.usb_ag.sequencer==null ||
        env.scoreboard==null)
      `uvm_fatal("HS_RX_REQUIRED","Active line peer and RX scoreboard required")
    env.usb_ag.score_hs_rx=1;
    env.scoreboard.require_expected_rx=1;
    bytes.push_back(8'h2d); bytes.push_back(8'hff); bytes.push_back(8'ha5);
    send_and_require("normal HS EOP",bytes);
    bytes.delete(); bytes.push_back(8'h00);
    send_and_require("HS SOF-length EOP",bytes,1);
    phase.drop_objection(this);
  endtask
endclass
