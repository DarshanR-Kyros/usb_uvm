// PHY-29 and PHY-30 use the peer's independent symbol oracle. The oracle
// checks the total number of system clocks and every clock within a bit slot.
class usb_phy_tx_data_rate_clk_test extends usb_phy_tx_corner_test;
  `uvm_component_utils(usb_phy_tx_data_rate_clk_test)
  function new(string name="usb_phy_tx_data_rate_clk_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    byte unsigned data[$];
    phase.raise_objection(this);
    wait(env_cfg.phy_cfg.vif.rst_n===1'b1);
    packets=env.tx_wire_checker.packets_checked;
    bytes_checked=env.scoreboard.serial_tx_bytes_checked;
    data.push_back(8'h00); send_and_check("rate_zero",data);
    data.delete(); data.push_back(8'hff); send_and_check("rate_stuff",data);
    data.delete(); repeat(32) data.push_back(8'h55);
    send_and_check("rate_alternating",data);
    phase.drop_objection(this);
  endtask
endclass

// PHY-31: measure DUT-to-DUT packet spacing at the digital TX pins.
// The minimum is configurable because gap ownership is an open design item.
class usb_phy_tx_inter_packet_gap_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_tx_inter_packet_gap_test)
  function new(string name="usb_phy_tx_inter_packet_gap_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    usb_directed_tx_seq seq;
    int period, gaps, idle_clocks, min_gap_bits;
    bit seen_packet, previous_valid, done;
    virtual usb_phy_if #(8) vif;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    min_gap_bits=-1;
    void'($value$plusargs("MIN_TX_GAP_BITS=%d",min_gap_bits));
    gaps=0;idle_clocks=0;seen_packet=0;previous_valid=0;done=0;
    fork
      begin
        while(!done) begin
          @(vif.cb_mon);
          if(vif.cb_mon.tx_valid===1'b1) begin
            if(!previous_valid && seen_packet) begin
              gaps++;
              `uvm_info("TX_GAP",$sformatf("speed=%s gap=%0d clocks (%0f bit periods)",env_cfg.speed.name(),idle_clocks,real'(idle_clocks)/period),UVM_LOW)
              if(min_gap_bits>=0 && idle_clocks<min_gap_bits*period)
                `uvm_error("TX_GAP",$sformatf("gap=%0d clocks below configured minimum=%0d",idle_clocks,min_gap_bits*period))
            end
            previous_valid=1;seen_packet=1;
          end else begin
            if(previous_valid) idle_clocks=0;
            if(seen_packet) idle_clocks++;
            previous_valid=0;
          end
        end
      end
      begin
        for(int n=0;n<3;n++) begin
          seq=usb_directed_tx_seq::type_id::create($sformatf("gap_packet_%0d",n));
          seq.packet_speed=env_cfg.speed;
          seq.bytes.push_back(8'h2d); seq.bytes.push_back(8'hff);
          seq.start(env.phy_ag.sequencer);
        end
        repeat(8) @(posedge vif.clk);
        done=1;
      end
    join
    if(gaps!=2) `uvm_error("TX_GAP",$sformatf("Expected 2 gaps; observed %0d",gaps))
    if(min_gap_bits<0) `uvm_warning("TX_GAP","MIN_TX_GAP_BITS was not specified; gap was measured but its minimum was not checked")
    phase.drop_objection(this);
  endtask
endclass

// Reuse full directed symbol/bit-stuff coverage with per-clock line checks.
class usb_phy_tx_line_integrity_test extends usb_phy_tx_corner_test;
  `uvm_component_utils(usb_phy_tx_line_integrity_test)
  function new(string name="usb_phy_tx_line_integrity_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
endclass

class usb_phy_tx_latency_phase_test extends usb_phy_tx_corner_test;
  `uvm_component_utils(usb_phy_tx_latency_phase_test)
  function new(string name="usb_phy_tx_latency_phase_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    virtual usb_phy_if #(8) vif=env_cfg.phy_cfg.vif;
    byte unsigned bytes[$];
    int cycle,first_accept,last_accept,first_wire,eop_start,eop_end,release_cycle;
    int sync_min,sync_max,eop_min,eop_max;
    bit bounded_sync,bounded_eop;
    bit prior_tx,prior_eop,done;
    phase.raise_objection(this);
    wait(vif.rst_n===1'b1);
    packets=env.tx_wire_checker.packets_checked;
    bytes_checked=env.scoreboard.serial_tx_bytes_checked;
    bounded_sync=$value$plusargs("TX_SYNC_LATENCY_MIN=%d",sync_min);
    bounded_sync &= $value$plusargs("TX_SYNC_LATENCY_MAX=%d",sync_max);
    bounded_eop=$value$plusargs("TX_EOP_LATENCY_MIN=%d",eop_min);
    bounded_eop &= $value$plusargs("TX_EOP_LATENCY_MAX=%d",eop_max);
    if(!bounded_sync || !bounded_eop)
      `uvm_warning("TX_LATENCY","Architecture latency limits not supplied; event ordering and wire behavior remain checked")
    for(int trial=0;trial<3;trial++) begin
      bytes.delete();
      repeat(16) bytes.push_back(trial==0 ? 8'hff : trial==1 ? 8'h00 : byte'($urandom));
      first_accept=-1;last_accept=-1;first_wire=-1;eop_start=-1;eop_end=-1;release_cycle=-1;
      prior_tx=0;prior_eop=0;done=0;cycle=0;
      fork
        begin
          while(!done) begin
            @(posedge vif.clk);
            cycle++;
            if(vif.sie_clk_en && vif.sie_valid && vif.sie_ready) begin
              if(vif.sie_sop) first_accept=cycle;
              if(vif.sie_eop) last_accept=cycle;
            end
            if(!prior_tx && vif.tx_valid) first_wire=cycle;
            if(prior_tx && !vif.tx_valid) release_cycle=cycle;
            if(!prior_eop && vif.tx_eop_active) eop_start=cycle;
            if(prior_eop && !vif.tx_eop_active) eop_end=cycle;
            prior_tx=vif.tx_valid;
            prior_eop=vif.tx_eop_active;
          end
        end
        begin
          send_and_check($sformatf("latency_%0d",trial),bytes);
          repeat(16) @(negedge vif.clk);
          done=1;
        end
      join
      if(first_accept<0 || last_accept<first_accept || first_wire<0 ||
         eop_start<=first_wire || eop_end<=eop_start || release_cycle!=eop_end)
        `uvm_error("TX_LATENCY",$sformatf("Invalid sequence accept=%0d/%0d wire=%0d EOP=%0d/%0d release=%0d",
          first_accept,last_accept,first_wire,eop_start,eop_end,release_cycle))
      else begin
        if(bounded_sync && (first_wire-first_accept<sync_min || first_wire-first_accept>sync_max))
          `uvm_error("TX_LATENCY",$sformatf("SYNC latency %0d outside [%0d,%0d]",first_wire-first_accept,sync_min,sync_max))
        if(bounded_eop && (eop_start-last_accept<eop_min || eop_start-last_accept>eop_max))
          `uvm_error("TX_LATENCY",$sformatf("EOP latency %0d outside [%0d,%0d]",eop_start-last_accept,eop_min,eop_max))
        `uvm_info("TX_LATENCY",$sformatf("speed=%s clocks accept-to-SYNC=%0d last-accept-to-EOP=%0d EOP-end-to-release=%0d",
          env_cfg.speed.name(),first_wire-first_accept,eop_start-last_accept,release_cycle-eop_end),UVM_LOW)
      end
    end
    phase.drop_objection(this);
  endtask
endclass

// PHY-02: exercise explicit byte counts and both boundary tags at each speed.
class usb_phy_tx_sie_lengths_test extends usb_phy_tx_corner_test;
  `uvm_component_utils(usb_phy_tx_sie_lengths_test)
  function new(string name="usb_phy_tx_sie_lengths_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    byte unsigned data[$];
    int lengths[5]='{1,2,3,16,64};
    phase.raise_objection(this);
    wait(env_cfg.phy_cfg.vif.rst_n===1'b1);
    packets=env.tx_wire_checker.packets_checked;
    bytes_checked=env.scoreboard.serial_tx_bytes_checked;
    foreach(lengths[n]) begin
      data.delete();
      for(int i=0;i<lengths[n];i++)
        data.push_back(i%3==0 ? 8'hff : i%3==1 ? 8'h00 : 8'ha5);
      send_and_check($sformatf("PHY02_length_%0d",lengths[n]),data);
    end
    phase.drop_objection(this);
  endtask
endclass
