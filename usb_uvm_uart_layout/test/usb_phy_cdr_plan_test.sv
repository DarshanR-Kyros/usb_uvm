// PHY-05/06: independently score packets through the new LS/FS CDR and HS
// retimer, and observe recovered-strobe cadence without assuming a lock FSM.
class usb_phy_cdr_plan_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_cdr_plan_test)
  function new(string name="usb_phy_cdr_plan_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  task send_and_check(int trial,int phase_clocks,int jitter);
    usb_slave_packet_seq pkt;
    virtual usb_phy_if #(8) vif=env_cfg.phy_cfg.vif;
    virtual usb_bus_if bus_vif=env_cfg.usb_bfm_cfg.bus_vif;
    int period,old_bytes,old_eop,strobe_count,last_strobe,cycle,gap,errors;
    bit done;
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    pkt=usb_slave_packet_seq::type_id::create($sformatf("cdr_trial_%0d",trial));
    pkt.packet_speed=env_cfg.speed;
    pkt.phase_offset_cycles=phase_clocks;
    pkt.jitter_cycles=jitter;
    pkt.payload.push_back(8'h2d);pkt.payload.push_back(8'h00);
    pkt.payload.push_back(8'hff);pkt.payload.push_back(8'ha5);
    old_bytes=env.scoreboard.rx_byte_count;
    old_eop=env.scoreboard.rx_eop_count;
    env.coverage.sample_cdr_stim(env_cfg.speed,phase_clocks,0,jitter);
    strobe_count=0;last_strobe=-1;cycle=0;errors=0;done=0;
    fork
      begin
        pkt.start(env.usb_ag.sequencer);
        repeat(32) @(negedge vif.clk);
        done=1;
      end
      begin
        while(!done) begin
          @(negedge vif.clk);
          cycle++;
          if(bus_vif.device_oe===1'b1 && vif.cdr_recovered_bit_clk===1'b1) begin
            strobe_count++;
            if({bus_vif.bus_dp,bus_vif.bus_dm} inside {2'b01,2'b10}) begin
              if(last_strobe>=0 && strobe_count>5) begin
                gap=cycle-last_strobe;
                if(gap<period-4 || gap>period+4) errors++;
              end
              last_strobe=cycle;
            end else last_strobe=-1;
          end
        end
      end
    join
    for(int t=0;t<period*25+512 && env.scoreboard.rx_eop_count==old_eop;t++)
      @(posedge vif.clk);
    if(env.scoreboard.rx_eop_count!=old_eop+1 ||
       env.scoreboard.rx_byte_count!=old_bytes+pkt.payload.size() ||
       strobe_count==0)
      `uvm_error("CDR_PLAN",$sformatf(
        "trial=%0d speed=%s expected bytes=%0d EOP=1 and recovered strobes; observed bytes=%0d EOP=%0d strobes=%0d",
        trial,env_cfg.speed.name(),pkt.payload.size(),
        env.scoreboard.rx_byte_count-old_bytes,env.scoreboard.rx_eop_count-old_eop,strobe_count))
    if(errors!=0)
      `uvm_error("CDR_CADENCE",$sformatf(
        "trial=%0d speed=%s intervals outside nominal +/-4 clocks=%0d",
        trial,env_cfg.speed.name(),errors))
    `uvm_info("CDR_PLAN",$sformatf(
      "trial=%0d speed=%s strobe_count=%0d intervals outside nominal +/-4 clocks=%0d",
      trial,env_cfg.speed.name(),strobe_count,errors),UVM_LOW)
    repeat(period*12+88) @(posedge vif.clk);
  endtask

  virtual task run_phase(uvm_phase phase);
    int period;
    phase.raise_objection(this);
    wait(env_cfg.phy_cfg.vif.rst_n===1'b1);
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    env.scoreboard.require_expected_rx=1;
    repeat(period*12+88) @(posedge env_cfg.phy_cfg.vif.clk);
    send_and_check(0,0,0);
    if(env_cfg.speed!=HS) begin
      send_and_check(1,period/4,0);
      send_and_check(2,period/2,1);
    end else begin
      send_and_check(1,0,0);
      send_and_check(2,0,0);
    end
    phase.drop_objection(this);
  endtask
endclass
