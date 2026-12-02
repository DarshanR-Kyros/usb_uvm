// PHY-33 deliberately violates the source contract on the DUT interface.
// Only the exact reports caused by the current injection are caught.
class usb_sie_violation_catcher extends uvm_report_catcher;
  `uvm_object_utils(usb_sie_violation_catcher)
  string expected_id;
  bit allow_missing_sop;
  int matched;
  int secondary;
  function new(string name="usb_sie_violation_catcher");
    super.new(name);
  endfunction
  virtual function action_e catch();
    if(get_severity()!=UVM_ERROR) return THROW;
    if(get_id()==expected_id) begin
      matched++;
      return CAUGHT;
    end
    if(allow_missing_sop && get_id()=="SIE_MISSING_SOP") begin
      secondary++;
      return CAUGHT;
    end
    if(expected_id=="SIE_STALL" && get_id()=="TX_WIRE" &&
       get_message()=="SIE changed a byte while sie_ready was low") begin
      secondary++;
      return CAUGHT;
    end
    return THROW;
  endfunction
endclass

class usb_phy_sie_violation_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_sie_violation_test)
  usb_sie_violation_catcher catcher;
  virtual usb_phy_if #(8) vif;

  function new(string name="usb_phy_sie_violation_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  task reset_after_injection();
    @(negedge vif.clk);
    vif.rst_n=0;
    vif.sie_valid=0;vif.sie_sop=0;vif.sie_eop=0;vif.sof_packet=0;
    vif.sie_data='0;vif.sie_clk_gate=1;
    repeat(10) @(negedge vif.clk);
    vif.rst_n=1;
    repeat(16) @(negedge vif.clk);
  endtask

  task arm(string id,bit missing_sop=0);
    catcher.expected_id=id;
    catcher.allow_missing_sop=missing_sop;
    catcher.matched=0;
    catcher.secondary=0;
  endtask

  task require_detection(string scenario,int kind);
    // Half a cycle separates the assertion report from this observation.
    @(negedge vif.clk);
    env.coverage.sample_sie_violation(env_cfg.speed,kind,catcher.matched!=0);
    if(catcher.matched==0)
      `uvm_error("SIE_NEGATIVE",$sformatf("%s expected report %s was not observed",scenario,catcher.expected_id))
    else
      `uvm_info("SIE_NEGATIVE",$sformatf("%s detected %s (%0d report(s), %0d related)",scenario,catcher.expected_id,catcher.matched,catcher.secondary),UVM_LOW)
  endtask

  task inject_stall_violation(int kind);
    string label;
    case(kind)
      0: label="valid dropped under stall";
      1: label="data changed under stall";
      2: label="SOP changed under stall";
      3: label="EOP changed under stall";
      4: label="SOF hint changed under stall";
    endcase
    arm("SIE_STALL",kind==2);
    @(negedge vif.clk);
    vif.sie_clk_gate=0;
    vif.sie_valid=1;vif.sie_sop=1;vif.sie_eop=0;
    vif.sof_packet=0;vif.sie_data=8'h35;
    @(negedge vif.clk);
    case(kind)
      0: vif.sie_valid=0;
      1: vif.sie_data=8'hca;
      2: vif.sie_sop=0;
      3: vif.sie_eop=1;
      4: vif.sof_packet=1;
    endcase
    require_detection(label,kind);
    reset_after_injection();
  endtask

  virtual task run_phase(uvm_phase phase);
    usb_directed_tx_seq recovery;
    int old_packets,old_bytes;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    catcher=usb_sie_violation_catcher::type_id::create("expected_sie_reports");
    uvm_report_cb::add(null,catcher);
    wait(vif.rst_n===1'b1);
    repeat(16) @(negedge vif.clk);
    for(int k=0;k<5;k++) inject_stall_violation(k);

    arm("SIE_DATA_UNKNOWN");
    @(negedge vif.clk);
    vif.sie_clk_gate=0;
    vif.sie_valid=1;vif.sie_sop=1;vif.sie_eop=1;
    vif.sie_data=8'hxx;
    require_detection("unknown data",5);
    reset_after_injection();

    arm("SIE_VALID_UNKNOWN");
    @(negedge vif.clk);
    vif.sie_clk_gate=0;
    vif.sie_valid=1'bx;vif.sie_sop=0;vif.sie_eop=0;
    require_detection("unknown valid",6);
    reset_after_injection();

    arm("SIE_MISSING_SOP");
    @(negedge vif.clk);
    vif.sie_clk_gate=0;
    vif.sie_valid=1;vif.sie_sop=0;vif.sie_eop=1;vif.sie_data=8'h55;
    require_detection("first byte without SOP",7);
    reset_after_injection();

    // Keeping valid asserted after EOP requires a new SOP for the next byte.
    begin
      phy_transaction offered;
      int timeout;
      arm("SIE_MISSING_SOP");
      offered=phy_transaction::type_id::create("last_byte");
      offered.speed=env_cfg.speed;offered.data=8'h3c;
      offered.valid=1;offered.sop=1;offered.eop=1;
      env.scoreboard.offered_tx_fifo.analysis_export.write(offered);
      @(negedge vif.clk);
      vif.sie_valid=1;vif.sie_sop=1;vif.sie_eop=1;vif.sie_data=8'h3c;
      for(timeout=0;timeout<1000000;timeout++) begin
        @(posedge vif.clk);
        if(vif.sie_clk_en && vif.sie_ready) break;
      end
      if(timeout==1000000)
        `uvm_error("SIE_NEGATIVE","No acceptance for EOP in held-valid test")
      @(negedge vif.clk);
      vif.sie_clk_gate=0;
      vif.sie_data=8'h56;vif.sie_sop=0;vif.sie_eop=0;vif.sie_valid=1;
      require_detection("valid held after EOP without new SOP",8);
      reset_after_injection();
    end

    // Construct a real accepted first byte, then offer a second SOP before EOP.
    begin
      phy_transaction offered;
      int timeout;
      arm("SIE_SECOND_SOP");
      offered=phy_transaction::type_id::create("first_byte");
      offered.speed=env_cfg.speed;offered.data=8'h2d;
      offered.valid=1;offered.sop=1;offered.eop=0;
      env.scoreboard.offered_tx_fifo.analysis_export.write(offered);
      @(negedge vif.clk);
      vif.sie_valid=1;vif.sie_sop=1;vif.sie_eop=0;vif.sie_data=8'h2d;
      for(timeout=0;timeout<1000000;timeout++) begin
        @(posedge vif.clk);
        if(vif.sie_clk_en && vif.sie_ready) break;
      end
      if(timeout==1000000)
        `uvm_error("SIE_NEGATIVE","No acceptance for first byte of second-SOP test")
      @(negedge vif.clk);
      vif.sie_data=8'h55;vif.sie_sop=1;vif.sie_valid=1;
      require_detection("second SOP before EOP",9);
      reset_after_injection();
    end

    catcher.expected_id="";
    uvm_report_cb::delete(null,catcher);
    old_packets=env.tx_wire_checker.packets_checked;
    old_bytes=env.scoreboard.serial_tx_bytes_checked;
    recovery=usb_directed_tx_seq::type_id::create("sie_recovery");
    recovery.packet_speed=env_cfg.speed;
    recovery.bytes.push_back(8'h2d);recovery.bytes.push_back(8'ha5);
    recovery.start(env.phy_ag.sequencer);
    for(int t=0;t<1000000 &&
        (env.tx_wire_checker.packets_checked==old_packets ||
         env.scoreboard.serial_tx_bytes_checked<old_bytes+2);t++)
      @(posedge vif.clk);
    if(env.tx_wire_checker.packets_checked!=old_packets+1 ||
       env.scoreboard.serial_tx_bytes_checked!=old_bytes+2)
      `uvm_error("SIE_NEGATIVE","Valid TX packet failed after negative SIE tests")
    phase.drop_objection(this);
  endtask
endclass
