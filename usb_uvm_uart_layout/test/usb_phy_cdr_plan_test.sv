// CDR plan feature IDs CDR-RESET-01 through CDR-TIMING-01.
// Run at both LS and FS. These are functional, top-integration checks; the
// internal arithmetic and complete USB analog tolerance mask need separate
// block-level verification and an analog timing model.
class usb_phy_cdr_plan_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_cdr_plan_test)
  virtual usb_phy_if #(8) vif;
  int scenario_count;
  int clock_enable_edges;
  int recovered_strobes;
  int acquired_edges;
  int tracked_edges;
  int loss_edges;

  function new(string name="usb_phy_cdr_plan_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  task idle_bits(int count);
    int period;
    period=(env_cfg.speed==LS) ? 320 : 40;
    repeat(count*period) @(posedge vif.clk);
  endtask

  task send_checked(string label, byte unsigned data[$],
                    int unsigned phase_offset=0,
                    int signed ppm=0,
                    int unsigned jitter=0);
    usb_slave_packet_seq pkt;
    int before_bytes,before_eop,before_errors,before_strobes;
    bit done;
    int this_acquire,this_track;
    int monitor_cycle,last_track_strobe,period,slack;
    pkt=usb_slave_packet_seq::type_id::create(label);
    pkt.packet_speed=env_cfg.speed;
    pkt.phase_offset_cycles=phase_offset;
    pkt.bit_rate_ppm=ppm;
    pkt.jitter_cycles=jitter;
    env.coverage.sample_cdr_stim(env_cfg.speed,phase_offset,ppm,jitter);
    foreach(data[i]) pkt.payload.push_back(data[i]);
    before_bytes=env.scoreboard.rx_byte_count;
    before_eop=env.scoreboard.rx_eop_count;
    before_errors=env.scoreboard.rx_error_count;
    before_strobes=recovered_strobes;
    this_acquire=0;this_track=0;done=0;
    monitor_cycle=0;last_track_strobe=-1;
    period=(env_cfg.speed==LS)?320:40;
    // Allows acquisition/loop settling. Exact source-bit timing is checked
    // separately by the TX wire oracle; this is a CDR strobe sanity window.
    slack=(env_cfg.speed==LS)?32:8;
    `uvm_info("CDR_PLAN",$sformatf(
      "%s speed=%s bytes=%0d phase=%0d ppm=%0d jitter=%0d",
      label,env_cfg.speed.name(),data.size(),phase_offset,ppm,jitter),UVM_LOW)
    fork
      begin pkt.start(env.usb_ag.sequencer); done=1; end
      begin
        while(!done) begin
          @(negedge vif.clk);
          monitor_cycle++;
          this_acquire |= (vif.cdr_state==2'd1);
          this_track |= (vif.cdr_state==2'd2);
          if(vif.cdr_state==2'd2 && vif.cdr_recovered_bit_clk) begin
            if(last_track_strobe>=0 &&
               (monitor_cycle-last_track_strobe < period-slack ||
                monitor_cycle-last_track_strobe > period+slack))
              `uvm_error("CDR_CADENCE",$sformatf(
                "%s tracked strobe gap=%0d clocks; nominal=%0d allowed=[%0d,%0d]",
                label,monitor_cycle-last_track_strobe,period,period-slack,period+slack))
            last_track_strobe=monitor_cycle;
          end else if(vif.cdr_state!=2'd2)
            last_track_strobe=-1;
        end
      end
    join
    for(int t=0;t<((env_cfg.speed==LS)?320:40)*20 &&
                  env.scoreboard.rx_eop_count==before_eop;t++) @(posedge vif.clk);
    if(env.scoreboard.rx_eop_count!=before_eop+1 ||
       env.scoreboard.rx_byte_count!=before_bytes+data.size() ||
       env.scoreboard.rx_error_count!=before_errors ||
       !this_acquire || !this_track || recovered_strobes==before_strobes)
      `uvm_error("CDR_PLAN",$sformatf(
        "%s expected one clean packet/%0d bytes, ACQUIRE/TRACK/strobe; actual EOP=%0d bytes=%0d errors=%0d ACQ=%0b TRACK=%0b strobes=%0d",
        label,data.size(),env.scoreboard.rx_eop_count-before_eop,
        env.scoreboard.rx_byte_count-before_bytes,
        env.scoreboard.rx_error_count-before_errors,this_acquire,this_track,
        recovered_strobes-before_strobes))
    scenario_count++;
    idle_bits(6);
  endtask

  task clean_pattern(string label,int length,int pattern);
    byte unsigned data[$];
    for(int i=0;i<length;i++)
      case(pattern)
        0:data.push_back(8'h2d);
        1:data.push_back(8'hff);
        2:data.push_back(i%2 ? 8'h55 : 8'haa);
        default:data.push_back(byte'(i*37+8'h61));
      endcase
    send_checked(label,data);
  endtask

  task change_speed(speed_t next_speed);
    if(vif.tx_valid || vif.RxActive || env_cfg.usb_bfm_cfg.bus_vif.device_oe)
      `uvm_fatal("CDR_PLAN","Speed switch attempted during active packet")
    @(negedge vif.clk);
    env_cfg.set_speed(next_speed);
    vif.usb_speed=next_speed;
    idle_bits(15);
  endtask

  task check_enable_divider(int clocks);
    int count,elapsed;
    count=0;elapsed=0;
    repeat(clocks) begin
      @(negedge vif.clk);
      count+=int'(vif.cdr_ce===1'b1);
      elapsed++;
    end
    if(count != ((env_cfg.speed==FS) ? elapsed : elapsed/8))
      `uvm_error("CDR_PLAN",$sformatf(
        "CDR clock enable speed=%s actual=%0d/%0d expected=%0d",
        env_cfg.speed.name(),count,elapsed,
        (env_cfg.speed==FS)?elapsed:elapsed/8))
  endtask

  task glitch_then_recover();
    usb_slave_glitch_seq glitch;
    int old_sop,old_errors,old_sync;
    old_sop=env.scoreboard.rx_sop_count;
    old_errors=env.scoreboard.rx_error_count;
    old_sync=env.scoreboard.rx_sync_error_count;
    glitch=usb_slave_glitch_seq::type_id::create("single_clk_glitch");
    glitch.packet_speed=env_cfg.speed;
    glitch.glitch_clocks=1;
    glitch.settle_clocks=(env_cfg.speed==LS)?640:80;
    glitch.start(env.usb_ag.sequencer);
    if(env.scoreboard.rx_sop_count!=old_sop ||
       env.scoreboard.rx_error_count!=old_errors ||
       env.scoreboard.rx_sync_error_count!=old_sync || vif.cdr_locked)
      `uvm_error("CDR_PLAN","One-clock idle glitch produced a false packet/error/lock")
    clean_pattern("after_glitch",3,2);
  endtask

  task fault_then_recover();
    usb_slave_packet_seq bad;
    int old_line,old_error;
    bad=usb_slave_packet_seq::type_id::create("cdr_se1_disturbance");
    bad.packet_speed=env_cfg.speed;
    bad.score_packet=0;
    bad.inject_se1=1;
    bad.inject_se1_after_byte=1;
    bad.payload.push_back(8'h2d);
    bad.payload.push_back(8'h00);
    bad.payload.push_back(8'hff);
    old_line=env.scoreboard.rx_line_error_count;
    old_error=env.scoreboard.rx_error_count;
    env.scoreboard.require_expected_rx=0;
    env.scoreboard.expect_line_err=1;
    env.scoreboard.expect_rx_error=1;
    bad.start(env.usb_ag.sequencer);
    idle_bits(12);
    if(env.scoreboard.rx_line_error_count!=old_line+1 ||
       env.scoreboard.rx_error_count!=old_error+1)
      `uvm_error("CDR_PLAN",$sformatf(
        "SE1 disturbance: expected one line/RxError, actual deltas=%0d/%0d",
        env.scoreboard.rx_line_error_count-old_line,
        env.scoreboard.rx_error_count-old_error))
    env.scoreboard.require_expected_rx=1;
    clean_pattern("after_lock_disturbance",3,0);
  endtask

  virtual task run_phase(uvm_phase phase);
    byte unsigned data[$],long_data[$];
    speed_t initial_speed;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    if(env_cfg.speed==HS) begin
      usb_slave_packet_seq hs_packet;
      int previous_bytes,previous_eop,strobe_count;
      bit completed;
      env.scoreboard.require_expected_rx=1;
      hs_packet=usb_slave_packet_seq::type_id::create("cdr_hs_packet");
      hs_packet.packet_speed=HS;
      hs_packet.payload.push_back(8'h2d);
      hs_packet.payload.push_back(8'ha5);
      hs_packet.payload.push_back(8'h00);
      previous_bytes=env.scoreboard.rx_byte_count;
      previous_eop=env.scoreboard.rx_eop_count;
      strobe_count=0;
      completed=0;
      repeat(88) @(posedge vif.clk);
      fork
        begin hs_packet.start(env.usb_ag.sequencer); completed=1; end
        begin
          while(!completed) begin
            @(negedge vif.clk);
            if(vif.cdr_recovered_bit_clk===1'b1) strobe_count++;
          end
        end
      join
      for(int t=0;t<512 && env.scoreboard.rx_eop_count==previous_eop;t++)
        @(posedge vif.clk);
      if(strobe_count==0 || env.scoreboard.rx_byte_count!=previous_bytes+3 ||
         env.scoreboard.rx_eop_count!=previous_eop+1)
        `uvm_error("PHY06_CDR_HS",$sformatf("HS expected recovered samples and 3 bytes with EOP; observed samples=%0d bytes=%0d EOP=%0d",
          strobe_count,env.scoreboard.rx_byte_count-previous_bytes,
          env.scoreboard.rx_eop_count-previous_eop))
      phase.drop_objection(this);
      return;
    end
    initial_speed=env_cfg.speed;
    env.scoreboard.require_expected_rx=1;
    fork monitor_cdr(); join_none
    idle_bits(15);
    check_enable_divider(80);

    // CDR-RESET-01: disabled idle has no recovered strobe, then a clean restart.
    @(negedge vif.clk);vif.analog_enable_req=0;
    idle_bits(4);
    if(vif.cdr_locked || vif.cdr_recovered_bit_clk || vif.cdr_state!=0)
      `uvm_error("CDR_PLAN","CDR remained active after analog receiver disable")
    @(negedge vif.clk);vif.analog_enable_req=1;
    idle_bits(15);
    clean_pattern("restart_fs_ls",3,0);

    // CDR-FS-RX-01 / CDR-LS-RX-01 / CDR-NRZI-01 / CDR-REC-OUT-01.
    clean_pattern("alternating",4,2);
    clean_pattern("stuffed_ff",4,1);
    clean_pattern("mixed_transitions",4,3);

    // CDR-ACQ-TRACK-01 / CDR-TIMING-01: different edge phase and
    // fractional frequency offsets, plus the one-clock alternating jitter.
    data.push_back(8'h2d);data.push_back(8'ha5);
    data.push_back(8'hff);data.push_back(8'h00);
    repeat(64) long_data.push_back(8'ha5);
    send_checked("quarter_bit_phase",data,(initial_speed==LS)?80:10);
    send_checked("half_bit_phase",data,(initial_speed==LS)?160:20);
    send_checked("rate_plus_500ppm",long_data,0,500);
    send_checked("rate_minus_500ppm",long_data,0,-500);
    send_checked("alternating_one_clock_jitter",data,0,0,1);

    // CDR-TRACK-STAB-01: long sparse and dense transition packets.
    clean_pattern("long_ones_run_with_stuff",64,1);
    clean_pattern("long_alternating",64,2);
    clean_pattern("back_to_back_reacquire",8,0);

    // CDR-GLITCH-01, CDR-LOSS-LOCK-01: error/status then scored recovery.
    glitch_then_recover();
    fault_then_recover();

    // CDR-SPEED-SWITCH-01: only switch at idle, and reacquire at both rates.
    change_speed((initial_speed==FS)?LS:FS);
    check_enable_divider(80);
    clean_pattern("after_speed_switch",4,2);
    change_speed(initial_speed);
    clean_pattern("after_speed_restore",4,0);
    if(acquired_edges==0 || tracked_edges==0 || recovered_strobes==0)
      `uvm_error("CDR_PLAN",$sformatf(
        "Missing CDR activity: ACQ=%0d TRACK=%0d recovered_strobes=%0d",
        acquired_edges,tracked_edges,recovered_strobes))
    `uvm_info("CDR_PLAN",$sformatf(
      "Scenarios=%0d CE=%0d ACQ=%0d TRACK=%0d LOSS=%0d strobes=%0d",
      scenario_count,clock_enable_edges,acquired_edges,tracked_edges,
      loss_edges,recovered_strobes),UVM_LOW)
    disable fork;
    phase.drop_objection(this);
  endtask

  // Read-only diagnostic sampling, independent of the packet-scoreboard path.
  task monitor_cdr();
    virtual usb_phy_if #(8) monitor_vif;
    monitor_vif=env_cfg.phy_cfg.vif;
    forever begin
      @(negedge monitor_vif.clk);
      if(monitor_vif.rst_n!==1'b1) continue;
      clock_enable_edges+=int'(monitor_vif.cdr_ce===1'b1);
      recovered_strobes+=int'(monitor_vif.cdr_recovered_bit_clk===1'b1);
      acquired_edges+=int'(monitor_vif.cdr_state==2'd1);
      tracked_edges+=int'(monitor_vif.cdr_state==2'd2);
      loss_edges+=int'(monitor_vif.cdr_state==2'd3);
    end
  endtask
endclass
