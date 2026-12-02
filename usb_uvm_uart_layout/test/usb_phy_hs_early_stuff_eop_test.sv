// HS illegal one-run before the first complete byte. rx_eop is byte-qualified,
// so a read-only detector probe is required to observe the packet termination.
class usb_phy_hs_early_stuff_eop_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_hs_early_stuff_eop_test)
  function new(string name="usb_phy_hs_early_stuff_eop_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    virtual usb_phy_if #(8) vif;
    usb_slave_packet_seq bad;
    byte unsigned clean[$];
    int old_bytes,old_eop,observed_eop,old_stuff,old_error;
    bit done,prior,detected,recovered;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    if(env_cfg.speed!=HS) `uvm_fatal("PHY26_EARLY","Use USB_SPEED=2")
    repeat(88) @(posedge vif.clk);
    bad=usb_slave_packet_seq::type_id::create("early_stuff_termination");
    bad.packet_speed=HS;bad.score_packet=0;
    bad.payload.push_back(8'hff);
    bad.payload.push_back(8'h00);
    bad.omit_stuffed_zero=1;
    bad.omit_stuff_after_byte=0;
    env.scoreboard.require_expected_rx=0;
    old_bytes=env.scoreboard.rx_byte_count;
    old_stuff=env.scoreboard.rx_stuff_error_count;
    old_error=env.scoreboard.rx_error_count;
    observed_eop=0;done=0;prior=0;
    fork
      begin
        bad.start(env.usb_ag.sequencer);
        repeat(512) @(posedge vif.clk);
        done=1;
      end
      begin
        while(!done) begin
          @(negedge vif.clk);
          if(vif.rx_internal_eop===1'b1 && !prior) observed_eop++;
          prior=(vif.rx_internal_eop===1'b1);
        end
      end
    join
    detected=(observed_eop!=0 && env.scoreboard.rx_byte_count==old_bytes &&
              env.scoreboard.rx_stuff_error_count==old_stuff &&
              env.scoreboard.rx_error_count==old_error && vif.RxActive===1'b0);
    if(!detected)
      `uvm_error("PHY26_EARLY",$sformatf(
        "expected HS termination, no byte, no stuffing/RxError, idle; observed detector=%0d bytes=%0d stuff=%0d error=%0d active=%b",
        observed_eop,env.scoreboard.rx_byte_count-old_bytes,
        env.scoreboard.rx_stuff_error_count-old_stuff,
        env.scoreboard.rx_error_count-old_error,vif.RxActive))
    repeat(88) @(posedge vif.clk);
    env.scoreboard.require_expected_rx=1;
    old_bytes=env.scoreboard.rx_byte_count;old_eop=env.scoreboard.rx_eop_count;
    clean.push_back(8'h2d);clean.push_back(8'ha5);
    env.usb_ag.send_packet(clean);
    for(int t=0;t<512 && env.scoreboard.rx_eop_count==old_eop;t++) @(posedge vif.clk);
    recovered=(env.scoreboard.rx_eop_count==old_eop+1 &&
               env.scoreboard.rx_byte_count==old_bytes+clean.size());
    env.coverage.sample_fault_matrix(HS,2,0,detected,recovered);
    if(!recovered)
      `uvm_error("PHY26_EARLY","Clean packet failed after early HS termination")
    phase.drop_objection(this);
  endtask
endclass
