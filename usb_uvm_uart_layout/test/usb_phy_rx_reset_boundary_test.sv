// USB_PHY_TC028: external SE0 -> sampled CDR pins -> LS/FS reset status.
// The threshold applies to consecutive *digital receiver samples*, not the
// first transition on the asynchronous external line.
class usb_phy_rx_reset_boundary_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_rx_reset_boundary_test)
  localparam int RESET_CLKS=1200; // 480 MHz * 2500 ns, phy_top defaults.
  function new(string name="usb_phy_rx_reset_boundary_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  task drive_and_check(int external_se0_clocks);
    usb_slave_reset_seq seq;
    virtual usb_phy_if #(8) vif;
    bit done,seen_reset;
    int run,max_run,cycle,threshold_cycle,assert_cycle,old_reset;
    vif=env_cfg.phy_cfg.vif;
    seq=usb_slave_reset_seq::type_id::create("reset_boundary");
    seq.reset_speed=env_cfg.speed;
    seq.reset_cycles=external_se0_clocks;
    old_reset=env.scoreboard.rx_bus_reset_count;
    done=0;seen_reset=0;run=0;max_run=0;
    cycle=0;threshold_cycle=-1;assert_cycle=-1;
    fork
      begin seq.start(env.usb_ag.sequencer);done=1;end
      begin
        while(!done) begin
          @(negedge vif.clk);
          cycle++;
          if(vif.cdr_dp_out===1'b0 && vif.cdr_dm_out===1'b0) begin
            run++;
            if(run>max_run) max_run=run;
            if(run==RESET_CLKS) threshold_cycle=cycle;
          end else run=0;
          if(vif.rx_bus_reset===1'b1) begin
            seen_reset=1;
            if(assert_cycle<0) assert_cycle=cycle;
          end
        end
      end
    join
    if(max_run>=RESET_CLKS) begin
      if(!seen_reset || env.scoreboard.rx_bus_reset_count!=old_reset+1)
        `uvm_error("RX_RESET_BOUNDARY",$sformatf(
          "USB_PHY_TC028 external SE0=%0d clocks; sampled SE0 run=%0d >=%0d; expected one top-level rx_bus_reset, observed level=%0b rising count=%0d",
          external_se0_clocks,max_run,RESET_CLKS,seen_reset,
          env.scoreboard.rx_bus_reset_count-old_reset))
      if(assert_cycle>=0 &&
         (assert_cycle<threshold_cycle || assert_cycle>threshold_cycle+24))
        `uvm_error("RX_RESET_BOUNDARY",$sformatf(
          "rx_bus_reset timing from digital threshold: threshold cycle=%0d, top assertion=%0d; allowed delay 0..24 PHY clocks",
          threshold_cycle,assert_cycle))
    end else if(seen_reset || env.scoreboard.rx_bus_reset_count!=old_reset)
      `uvm_error("RX_RESET_BOUNDARY",$sformatf(
        "USB_PHY_TC028 false reset: external SE0=%0d sampled run=%0d (<%0d) top status=%0b rising count=%0d",
        external_se0_clocks,max_run,RESET_CLKS,seen_reset,
        env.scoreboard.rx_bus_reset_count-old_reset))
    // Long external SE0 must reach the sampled digital receiver and assert.
    if(external_se0_clocks>=RESET_CLKS+400 &&
       (max_run<RESET_CLKS || !seen_reset))
      `uvm_error("RX_RESET_BOUNDARY",$sformatf(
        "USB_PHY_TC028 long external SE0=%0d clocks failed end-to-end: CDR sampled SE0 max=%0d, SIE reset=%0b",
        external_se0_clocks,max_run,seen_reset))
    `uvm_info("RX_RESET_BOUNDARY",$sformatf(
      "external SE0=%0d, sampled run=%0d, top reset=%0b, rising count delta=%0d",
      external_se0_clocks,max_run,seen_reset,
      env.scoreboard.rx_bus_reset_count-old_reset),UVM_LOW)
    repeat((env_cfg.speed==LS)?640:80) @(posedge vif.clk);
    if(vif.rx_bus_reset===1'b1)
      `uvm_error("RX_RESET_BOUNDARY","Top bus-reset status remained asserted after line returned to J")
  endtask

  virtual task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    wait(env_cfg.phy_cfg.vif.rst_n===1'b1);
    if(env_cfg.speed==HS) begin
      usb_slave_line_state_seq idle;
      byte unsigned clean[$];
      int old_reset,old_bytes,old_eop;
      idle=usb_slave_line_state_seq::type_id::create("hs_idle");
      idle.packet_speed=HS;idle.requested_state=2'b00;idle.hold_clocks=1600;
      old_reset=env.scoreboard.rx_bus_reset_count;
      idle.start(env.usb_ag.sequencer);
      repeat(32) @(posedge env_cfg.phy_cfg.vif.clk);
      if(env.scoreboard.rx_bus_reset_count!=old_reset ||
         env_cfg.phy_cfg.vif.rx_bus_reset!==1'b0)
        `uvm_error("RX_RESET_BOUNDARY","HS idle SE0 incorrectly asserted LS/FS bus reset")
      repeat(88) @(posedge env_cfg.phy_cfg.vif.clk);
      env.scoreboard.require_expected_rx=1;
      old_eop=env.scoreboard.rx_eop_count;old_bytes=env.scoreboard.rx_byte_count;
      clean.push_back(8'h2d);clean.push_back(8'ha5);
      env.usb_ag.send_packet(clean);
      for(int t=0;t<512 && env.scoreboard.rx_eop_count==old_eop;t++)
        @(posedge env_cfg.phy_cfg.vif.clk);
      if(env.scoreboard.rx_eop_count!=old_eop+1 ||
         env.scoreboard.rx_byte_count!=old_bytes+clean.size())
        `uvm_error("RX_RESET_BOUNDARY","HS receive failed after idle SE0")
      phase.drop_objection(this);
      return;
    end
    repeat((env_cfg.speed==LS)?3200:400) @(posedge env_cfg.phy_cfg.vif.clk);
    drive_and_check(1199);
    drive_and_check(1200);
    drive_and_check(1600);
    phase.drop_objection(this);
  endtask
endclass
