// Common-speed randomized SE1, malformed SYNC and bit-stuff violation.
class usb_phy_random_fault_recovery_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_random_fault_recovery_test)
  function new(string name="usb_phy_random_fault_recovery_test", uvm_component parent=null);
    super.new(name,parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    usb_slave_packet_seq fault;
    byte unsigned clean[$];
    int unsigned iterations, choice, speed_value, position, period;
    int before_status, before_eop, before_bytes, fault_start, max_prefix;
    int forced_choice,forced_speed,forced_position;
    virtual usb_phy_if #(8) vif;
    bit fault_detected,recovery_seen;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    iterations=12;
    void'($value$plusargs("FAULT_ITERATIONS=%d",iterations));
    forced_choice=-1;forced_speed=-1;forced_position=-1;
    void'($value$plusargs("FORCE_FAULT_KIND=%d",forced_choice));
    void'($value$plusargs("FORCE_FAULT_SPEED=%d",forced_speed));
    void'($value$plusargs("FORCE_FAULT_POSITION=%d",forced_position));
    if(forced_choice < -1 || forced_choice > 4 || forced_speed < -1 || forced_speed > 2 ||
       forced_position < -1 || forced_position > 2)
      `uvm_fatal("FAULT_RANDOM","Forced fault arguments outside supported ranges")
    for(int n=0;n<iterations;n++) begin
      if(!std::randomize(choice,speed_value,position) with {
        choice inside {[0:4]}; speed_value inside {[0:2]}; position inside {[0:2]};
        if (choice==2 && speed_value==2) position inside {[1:2]};
      }) `uvm_fatal("FAULT_RANDOM","Randomization failed")
      if(forced_choice>=0) choice=forced_choice;
      if(forced_speed>=0) speed_value=forced_speed;
      if(forced_position>=0) position=forced_position;
      if(speed_value==2 && choice==2 && position==0)
        `uvm_fatal("FAULT_RANDOM","HS stuff-termination test requires a complete prefix byte for the RX EOP marker")
      if(vif.tx_valid || vif.RxActive || env_cfg.usb_bfm_cfg.bus_vif.device_oe)
        `uvm_fatal("FAULT_RANDOM","Cannot change speed while bus or receiver is active")
      @(negedge vif.clk);
      env_cfg.set_speed(speed_t'(speed_value));
      vif.usb_speed=speed_t'(speed_value);
      period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
      repeat(period*12+88) @(posedge vif.clk);
      fault=usb_slave_packet_seq::type_id::create($sformatf("fault_%0d",n));
      fault.packet_speed=env_cfg.speed;
      fault.score_packet=0;
      fault.payload.push_back(8'h2d);
      fault.payload.push_back(8'h00);
      fault.payload.push_back(8'h55);
      fault.payload.push_back(8'ha5);
      env.scoreboard.require_expected_rx=0;
      env.scoreboard.expect_rx_error=(choice==0 || (choice inside {2,3} && env_cfg.speed!=HS));
      env.scoreboard.expect_align_err=(choice==4);
      env.scoreboard.expect_line_err=(choice==0);
      env.scoreboard.expect_sync_err=(choice==1);
      env.scoreboard.expect_stuff_err=(choice inside {2,3} && env_cfg.speed!=HS);
      if(choice==0) begin
        fault.inject_se1=1;
        fault.inject_se1_after_byte=position;
        before_status=env.scoreboard.rx_line_error_count;
      end else if(choice==1) begin
        fault.sync_alt_symbols=5;
        before_status=env.scoreboard.rx_sync_error_count;
      end else if(choice==4) begin
        fault.partial_bit_count=$urandom_range(7,1);
        fault.partial_value=0;
        before_status=env.scoreboard.rx_align_error_count;
      end else if(choice==3) begin
        fault.stuck_after_byte=position;
        fault.stuck_symbols=12;
        fault.stuck_k=bit'($urandom);
        fault.omit_eop=1;
        before_status=(env_cfg.speed==HS) ? env.scoreboard.rx_eop_count : env.scoreboard.rx_stuff_error_count;
      end else begin
        // The preceding zeros make the selected FF byte start a new run.
        // In HS the deliberate stuff violation terminates the packet as EOP.
        fault.payload.delete();
        fault.payload.push_back(8'h00);
        fault.payload.push_back(8'h00);
        fault.payload.push_back(8'h00);
        fault.payload[position]=8'hff;
        fault.omit_stuffed_zero=1;
        fault.omit_stuff_after_byte=position;
        before_status=(env_cfg.speed==HS) ? env.scoreboard.rx_eop_count : env.scoreboard.rx_stuff_error_count;
      end
      fault_start=env.scoreboard.rx_byte_count;
      case(choice)
        0,3: max_prefix=position+1;
        1: max_prefix=0;
        2: max_prefix=position;
        4: max_prefix=fault.payload.size();
      endcase
      `uvm_info("FAULT_RANDOM",$sformatf("iteration=%0d speed=%s fault=%0d position=%0d",n,env_cfg.speed.name(),choice,position),UVM_LOW)
      fault.start(env.usb_ag.sequencer);
      for(int t=0;t<period*30+512;t++) begin
        if((choice==4 && env.scoreboard.rx_align_error_count>before_status) ||
           (choice==0 && env.scoreboard.rx_line_error_count>before_status) ||
           (choice==1 && env.scoreboard.rx_sync_error_count>before_status) ||
           (choice inside {2,3} && env_cfg.speed!=HS && env.scoreboard.rx_stuff_error_count>before_status) ||
           (choice inside {2,3} && env_cfg.speed==HS && env.scoreboard.rx_eop_count>before_status)) break;
        @(posedge vif.clk);
      end
      fault_detected=((choice==4 && env.scoreboard.rx_align_error_count==before_status+1) ||
         (choice==0 && env.scoreboard.rx_line_error_count==before_status+1) ||
         (choice==1 && env.scoreboard.rx_sync_error_count==before_status+1) ||
         (choice inside {2,3} && env_cfg.speed!=HS && env.scoreboard.rx_stuff_error_count==before_status+1) ||
         (choice inside {2,3} && env_cfg.speed==HS && env.scoreboard.rx_eop_count==before_status+1));
      if(!fault_detected)
        `uvm_error("FAULT_RANDOM",$sformatf("iteration=%0d speed=%s fault=%0d expected one event; observed line=%0d sync=%0d stuff=%0d eop=%0d",n,env_cfg.speed.name(),choice,env.scoreboard.rx_line_error_count,env.scoreboard.rx_sync_error_count,env.scoreboard.rx_stuff_error_count,env.scoreboard.rx_eop_count))
      repeat(period*12+88) @(posedge vif.clk);
      if(env.scoreboard.rx_byte_count-fault_start>max_prefix)
        `uvm_error("FAULT_PREFIX",$sformatf(
          "iteration=%0d speed=%s fault=%0d position=%0d expected at most %0d intact prefix bytes, observed %0d",
          n,env_cfg.speed.name(),choice,position,max_prefix,
          env.scoreboard.rx_byte_count-fault_start))
      for(int i=0;i<env.scoreboard.rx_byte_count-fault_start && i<max_prefix;i++)
        if(env.scoreboard.rx_byte_history[fault_start+i]!==fault.payload[i])
          `uvm_error("FAULT_PREFIX",$sformatf(
            "iteration=%0d speed=%s byte=%0d expected=%02h observed=%02h",
            n,env_cfg.speed.name(),i,fault.payload[i],
            env.scoreboard.rx_byte_history[fault_start+i]))
      before_eop=env.scoreboard.rx_eop_count;
      before_bytes=env.scoreboard.rx_byte_count;
      env.scoreboard.require_expected_rx=1;
      env.scoreboard.expect_rx_error=0;
      env.scoreboard.expect_align_err=0;
      env.scoreboard.expect_line_err=0;
      env.scoreboard.expect_stuff_err=0;
      env.scoreboard.expect_sync_err=0;
      clean.delete(); clean.push_back(8'h2d); clean.push_back(8'ha5);
      env.usb_ag.send_packet(clean);
      for(int t=0;t<period*25+512 && env.scoreboard.rx_eop_count==before_eop;t++) @(posedge vif.clk);
      recovery_seen=(env.scoreboard.rx_eop_count==before_eop+1 &&
                     env.scoreboard.rx_byte_count==before_bytes+clean.size());
      env.coverage.sample_fault_matrix(env_cfg.speed,choice,position,fault_detected,recovery_seen);
      if(!recovery_seen)
        `uvm_error("FAULT_RANDOM",$sformatf("iteration=%0d speed=%s clean recovery expected packets=1 bytes=%0d observed packets=%0d bytes=%0d",n,env_cfg.speed.name(),clean.size(),env.scoreboard.rx_eop_count-before_eop,env.scoreboard.rx_byte_count-before_bytes))
      repeat(period*12+88) @(posedge vif.clk);
    end
    phase.drop_objection(this);
  endtask
endclass
