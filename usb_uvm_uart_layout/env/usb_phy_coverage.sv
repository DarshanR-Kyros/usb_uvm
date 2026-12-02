// Coverage is sampled from observed PHY outputs and accepted SIE inputs.
class usb_phy_coverage extends uvm_component;
  `uvm_component_utils(usb_phy_coverage)
  virtual usb_phy_if #(8) vif;
  int tx_len, rx_len;
  covergroup cg_fault_matrix with function sample(speed_t speed,int kind,int position,
                                                bit detected,bit recovered);
    option.per_instance=1;
    cp_speed: coverpoint speed {bins ls={LS};bins fs={FS};bins hs={HS};}
    cp_kind: coverpoint kind {bins line={0};bins sync={1};bins stuff={2};bins stuck={3};bins partial={4};}
    cp_position: coverpoint position {bins early={0};bins middle={1};bins late={2};}
    cp_detected: coverpoint detected {bins yes={1};bins no={0};}
    cp_recovered: coverpoint recovered {bins yes={1};bins no={0};}
    speed_kind_position: cross cp_speed,cp_kind,cp_position;
    speed_kind_detection: cross cp_speed,cp_kind,cp_detected,cp_recovered;
  endgroup
  function void sample_fault_matrix(speed_t speed,int kind,int position,bit detected,bit recovered);
    cg_fault_matrix.sample(speed,kind,position,detected,recovered);
  endfunction
  covergroup cg_turnaround with function sample(speed_t speed,int gap);
    option.per_instance=1;
    cp_speed: coverpoint speed {bins ls={LS};bins fs={FS};bins hs={HS};}
    cp_gap: coverpoint gap {bins short_gap={[2:4]};bins hs_gap={[8:24]};}
    speed_gap: cross cp_speed,cp_gap;
  endgroup
  function void sample_turnaround(speed_t speed,int gap);
    cg_turnaround.sample(speed,gap);
  endfunction
  covergroup cg_sie_violation with function sample(speed_t speed,int kind,bit detected);
    option.per_instance=1;
    cp_speed: coverpoint speed {bins ls={LS};bins fs={FS};bins hs={HS};}
    cp_kind: coverpoint kind {bins valid_drop={0};bins data={1};bins sop={2};
      bins eop={3};bins sof={4};bins unknown_data={5};bins unknown_valid={6};
      bins missing_sop={7};bins held_valid={8};bins second_sop={9};}
    cp_detected: coverpoint detected {bins yes={1};bins no={0};}
    speed_kind_detected: cross cp_speed,cp_kind,cp_detected;
  endgroup
  function void sample_sie_violation(speed_t speed,int kind,bit detected);
    cg_sie_violation.sample(speed,kind,detected);
  endfunction
  covergroup cg_mixed with function sample(speed_t speed,int action);
    option.per_instance=1;
    cp_speed: coverpoint speed {bins ls={LS};bins fs={FS};bins hs={HS};}
    cp_action: coverpoint action {bins tx={0};bins rx={1};bins fault_recovery={2};bins reset_recovery={3};bins reset_tx={4};bins reset_rx={5};}
    speed_action: cross cp_speed,cp_action;
  endgroup
  function void sample_mixed(speed_t speed,int action);
    cg_mixed.sample(speed,action);
  endfunction
  covergroup cg_eb_random with function sample(speed_t speed,int length,int stall_phase,bit complete);
    option.per_instance=1;
    cp_speed: coverpoint speed {bins ls={LS}; bins fs={FS}; bins hs={HS};}
    cp_length: coverpoint length {bins one={1}; bins short_pkt={[2:3]}; bins longer={[4:$]};}
    cp_phase: coverpoint stall_phase {bins phases[]={[0:7]};}
    cp_result: coverpoint complete {bins completed={1}; bins failed={0};}
    speed_length: cross cp_speed,cp_length;
    speed_phase_result: cross cp_speed,cp_phase,cp_result;
  endgroup
  function void sample_eb_random(speed_t speed,int length,int phase,bit complete);
    cg_eb_random.sample(speed,length,phase,complete);
  endfunction
  covergroup cg_reset_phase with function sample(speed_t speed,int reset_case);
    option.per_instance=1;
    cp_speed: coverpoint speed {bins ls={LS}; bins fs={FS}; bins hs={HS};}
    cp_phase: coverpoint reset_case {
      bins power_on={0}; bins tx_sync={1}; bins rx_active={2};
      bins tx_data={3}; bins tx_stuff={4}; bins tx_eop={5};
      bins rx_sync={6}; bins rx_data={7}; bins rx_eop={8};
    }
    speed_phase: cross cp_speed,cp_phase;
  endgroup
  function void sample_reset_phase(speed_t speed,int reset_case);
    cg_reset_phase.sample(speed,reset_case);
  endfunction
  covergroup cg_fault_position with function sample(speed_t speed,int position,bit detected,bit recovered);
    option.per_instance=1;
    cp_speed: coverpoint speed {bins ls={LS}; bins fs={FS}; bins hs={HS};}
    cp_position: coverpoint position {bins first={0}; bins middle={[1:2]}; bins last={3};}
    cp_detected: coverpoint detected {bins yes={1}; bins no={0};}
    cp_recovered: coverpoint recovered {bins yes={1}; bins no={0};}
    speed_position_detected: cross cp_speed,cp_position,cp_detected;
    speed_recovered: cross cp_speed,cp_recovered;
  endgroup
  function void sample_fault_position(speed_t speed,int position,bit detected,bit recovered);
    cg_fault_position.sample(speed,position,detected,recovered);
  endfunction
  covergroup cg_tx with function sample(speed_t speed, int length,
                                        bit sof, bit stuffing_pattern);
    option.per_instance = 1;
    cp_speed: coverpoint speed { bins ls={LS}; bins fs={FS}; bins hs={HS}; }
    cp_len: coverpoint length { bins one={1}; bins short_pkt={[2:4]}; bins long_pkt={[5:$]}; }
    cp_sof: coverpoint sof { bins normal={0}; bins sof={1}; }
    cp_stuff: coverpoint stuffing_pattern { bins no={0}; bins yes={1}; }
    speed_length: cross cp_speed,cp_len;
  endgroup
  covergroup cg_rx with function sample(speed_t speed, int length,
                                        bit rx_error, bit stuff, bit align,
                                        bit line_error, bit bus_reset,
                                        bit overflow);
    option.per_instance = 1;
    cp_speed: coverpoint speed { bins ls={LS}; bins fs={FS}; bins hs={HS}; }
    cp_len: coverpoint length { bins empty={0}; bins one={1}; bins multiple={[2:$]}; }
    cp_error: coverpoint rx_error { bins clean={0}; bins error={1}; }
    cp_stuff: coverpoint stuff { bins no={0}; bins yes={1}; }
    cp_align: coverpoint align { bins no={0}; bins yes={1}; }
    cp_line: coverpoint line_error { bins no={0}; bins yes={1}; }
    cp_reset: coverpoint bus_reset { bins no={0}; bins yes={1}; }
    cp_overflow: coverpoint overflow { bins no={0}; bins yes={1}; }
    speed_error: cross cp_speed,cp_error;
  endgroup
  covergroup cg_status with function sample(speed_t speed, bit stuff,
                               bit align, bit line_error, bit sync,
                               bit bus_reset, bit overflow);
    option.per_instance=1;
    cp_speed: coverpoint speed {bins ls={LS};bins fs={FS};bins hs={HS};}
    cp_status: coverpoint {stuff,align,line_error,sync,bus_reset,overflow} {
      bins stuff_error={6'b100000};
      bins align_error={6'b010000};
      bins line_error={6'b001000};
      bins sync_error={6'b000100};
      bins bus_reset={6'b000010};
      bins eb_overflow={6'b000001};
      bins combinations=default;
    }
    speed_status: cross cp_speed,cp_status;
  endgroup

  covergroup cg_cdr_state with function sample(speed_t speed,
                                                bit [1:0] state,
                                                bit strobe);
    option.per_instance=1;
    cp_speed: coverpoint speed {bins ls={LS};bins fs={FS};}
    cp_state: coverpoint state {bins idle={0};bins acquire={1};
                               bins track={2};bins loss={3};}
    cp_strobe: coverpoint strobe {bins absent={0};bins present={1};}
    speed_state: cross cp_speed,cp_state;
  endgroup
  covergroup cg_cdr_stim with function sample(speed_t speed,
                    int phase_clocks,int ppm,int jitter);
    option.per_instance=1;
    cp_speed: coverpoint speed {bins ls={LS};bins fs={FS};bins hs={HS};}
    cp_phase: coverpoint phase_clocks {bins zero={0};bins shifted={[1:$]};}
    cp_rate: coverpoint ppm {bins neg={[-2500:-1]};bins nominal={0};
                             bins pos={[1:2500]};}
    cp_jitter: coverpoint jitter {bins none={0};bins one={1};}
    speed_rate: cross cp_speed,cp_rate;
  endgroup
  covergroup cg_line_state with function sample(speed_t speed,logic [1:0] state);
    option.per_instance=1;
    cp_speed: coverpoint speed {bins ls={LS};bins fs={FS};bins hs={HS};}
    cp_state: coverpoint state {bins se0={2'b00};bins dm_high={2'b01};
                               bins dp_high={2'b10};bins se1={2'b11};}
    speed_state:cross cp_speed,cp_state;
  endgroup

  function void sample_cdr_stim(speed_t speed,int phase_clocks,int ppm,int jitter);
    cg_cdr_stim.sample(speed,phase_clocks,ppm,jitter);
  endfunction

  function new(string name="usb_phy_coverage",uvm_component parent=null);
    super.new(name,parent); cg_fault_matrix=new(); cg_turnaround=new(); cg_sie_violation=new(); cg_mixed=new(); cg_eb_random=new(); cg_reset_phase=new(); cg_fault_position=new(); cg_tx=new(); cg_rx=new(); cg_status=new();
    cg_cdr_state=new();cg_cdr_stim=new();cg_line_state=new();
  endfunction
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual usb_phy_if #(8))::get(this,"","vif",vif))
      `uvm_fatal("USB_COV","Missing usb_phy_if")
  endfunction
  task run_phase(uvm_phase phase);
    bit tx_sof, tx_stuff_pattern;
    bit rx_error_seen, stuff_seen, align_seen, line_seen, reset_seen, overflow_seen;
    bit rx_active_prev;
    bit [5:0] old_flags,new_flags;
    forever begin
      @(vif.cb_mon);
      if (vif.cb_mon.rst_n !== 1'b1) begin
        tx_len=0;rx_len=0;rx_active_prev=0;
        tx_sof=0;tx_stuff_pattern=0;
        rx_error_seen=0;stuff_seen=0;align_seen=0;line_seen=0;reset_seen=0;
        overflow_seen=0;
        old_flags='0;
        continue;
      end
      if(vif.cb_mon.usb_speed inside {LS,FS})
        cg_cdr_state.sample(vif.cb_mon.usb_speed,vif.cdr_state,
                            vif.cdr_recovered_bit_clk);
      if(vif.cb_mon.sie_clk_en===1'b1)
        cg_line_state.sample(vif.cb_mon.usb_speed,vif.cb_mon.LineState);
      // The RX byte and status registers are SIE clock-enable snapshots.
      if (vif.cb_mon.sie_clk_en !== 1'b1) continue;
      if (vif.cb_mon.sie_valid && vif.cb_mon.sie_ready) begin
        if (vif.cb_mon.sie_sop) begin
          tx_len=0;tx_sof=vif.cb_mon.sof_packet;tx_stuff_pattern=0;
        end
        tx_len++;
        if (vif.cb_mon.sie_data == 8'hff) tx_stuff_pattern=1;
        if (vif.cb_mon.sie_eop)
          cg_tx.sample(vif.cb_mon.usb_speed,tx_len,tx_sof,tx_stuff_pattern);
      end
      if (vif.cb_mon.RxActive && !rx_active_prev) begin
        rx_len=0;
        rx_error_seen=0;stuff_seen=0;align_seen=0;line_seen=0;reset_seen=0;
        overflow_seen=0;
      end
      if (vif.cb_mon.RxActive) begin
        if (vif.cb_mon.RxValid) rx_len++;
        rx_error_seen |= vif.cb_mon.RxError;
        stuff_seen |= vif.cb_mon.rx_stuff_err;
        align_seen |= vif.cb_mon.rx_align_err;
        line_seen |= vif.cb_mon.rx_line_err;
        reset_seen |= vif.cb_mon.rx_bus_reset;
        overflow_seen |= vif.cb_mon.rx_eb_overflow;
      end
      new_flags={vif.cb_mon.rx_stuff_err,vif.cb_mon.rx_align_err,
                 vif.cb_mon.rx_line_err,vif.cb_mon.rx_sync_err,
                 vif.cb_mon.rx_bus_reset,vif.cb_mon.rx_eb_overflow};
      if ((new_flags & ~old_flags) != 6'b0)
        cg_status.sample(vif.cb_mon.usb_speed,new_flags[5],new_flags[4],
                         new_flags[3],new_flags[2],new_flags[1],new_flags[0]);
      old_flags=new_flags;
      if (!vif.cb_mon.RxActive && rx_active_prev)
        cg_rx.sample(vif.cb_mon.usb_speed,rx_len,rx_error_seen,stuff_seen,
                     align_seen,line_seen,reset_seen,overflow_seen);
      rx_active_prev=vif.cb_mon.RxActive;
    end
  endtask
  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("USB_COV",$sformatf("TX=%0.1f%% RX=%0.1f%% STATUS=%0.1f%% CDR_STATE=%0.1f%% CDR_STIM=%0.1f%% LINE=%0.1f%%",
              cg_tx.get_inst_coverage(),cg_rx.get_inst_coverage(),
              cg_status.get_inst_coverage(),cg_cdr_state.get_inst_coverage(),
              cg_cdr_stim.get_inst_coverage(),cg_line_state.get_inst_coverage()),UVM_NONE)
    `uvm_info("USB_COV_PLAN",$sformatf(
      "fault_matrix=%0.1f%% turnaround=%0.1f%% SIE=%0.1f%% mixed=%0.1f%% EB=%0.1f%% reset=%0.1f%% fault_position=%0.1f%%",
      cg_fault_matrix.get_inst_coverage(),cg_turnaround.get_inst_coverage(),
      cg_sie_violation.get_inst_coverage(),cg_mixed.get_inst_coverage(),
      cg_eb_random.get_inst_coverage(),cg_reset_phase.get_inst_coverage(),
      cg_fault_position.get_inst_coverage()),UVM_NONE)
  endfunction
endclass
