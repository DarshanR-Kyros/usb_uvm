// RESET_CASE=0: initialization; 1: reset during TX; 2: reset during RX.
// RX case uses the real LS/FS CDR; HS RX has no implementation in this RTL.
class usb_phy_reset_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_reset_test)
  virtual usb_phy_if #(8) vif;
  virtual usb_bus_if bus_vif;
  function new(string name="usb_phy_reset_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  task pulse_reset();
    @(negedge vif.clk);
    vif.rst_n=0;
    repeat (10) @(negedge vif.clk);
    if (vif.tx_valid!==1'b0 || vif.RxActive!==1'b0 ||
        vif.RxValid!==1'b0 || vif.RxError!==1'b0 ||
        vif.rx_bus_reset!==1'b0 || vif.rx_eb_overflow!==1'b0)
      `uvm_error("RESET","TX/RX valid or status remained asserted during reset")
    vif.rst_n=1;
    repeat (4) @(posedge vif.clk);
  endtask

  task drive_line(bit p,bit m,bit serial_level,int clocks);
    @(negedge vif.clk);
    bus_vif.device_oe=1;
    bus_vif.device_dp=p;
    bus_vif.device_dm=m;
    vif.analog_serial=serial_level;
    repeat (clocks) @(negedge vif.clk);
  endtask

  task interrupt_rx(int which_case);
    usb_slave_packet_seq packet;
    int period;
    int waited;
    byte unsigned recovery[$];
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    repeat (period*10) @(negedge vif.clk);
    // The elastic buffer withholds RxActive until PREFILL bytes arrive.
    packet=usb_slave_packet_seq::type_id::create("reset_interrupted_packet");
    packet.packet_speed=env_cfg.speed;
    packet.score_packet=0;
    repeat(20) packet.payload.push_back(8'h2d);
    fork
      packet.start(env.usb_ag.sequencer);
      begin
        if(which_case==2) begin
          waited=0;
          while (vif.RxActive!==1'b1 && waited<period*80+512) begin
            @(posedge vif.clk);
            waited++;
          end
          if (vif.RxActive!==1'b1)
            `uvm_error("RESET_RX","Buffered packet did not become active before reset")
          else pulse_reset();
        end else begin
          int slot,timeout;
          slot=(which_case==6) ? 2 :
               (which_case==7) ? ((env_cfg.speed==HS ? 32 : 8)+16) :
                                  ((env_cfg.speed==HS ? 32 : 8)+160);
          for(timeout=0;timeout<period*20+512 && bus_vif.device_oe!==1'b1;timeout++)
            @(negedge vif.clk);
          if(bus_vif.device_oe!==1'b1)
            `uvm_error("RESET_RX","Peer packet did not start before reset deadline")
          else begin
            repeat(slot*period) @(negedge vif.clk);
            pulse_reset();
          end
        end
      end
    join
    @(negedge vif.clk);
    bus_vif.device_oe=0;
    vif.analog_serial=1;
    repeat (period*12) @(posedge vif.clk);
    env.scoreboard.require_expected_rx=1;
    recovery.push_back(8'h2d);
    recovery.push_back(8'h00);
    env.usb_ag.send_packet(recovery);
    for (int t=0;t<period*12+512 && env.scoreboard.rx_eop_count==0;t++)
      @(posedge vif.clk);
    if (env.scoreboard.rx_eop_count==0)
      `uvm_error("RESET_RX","No recovered RX packet after reset")
  endtask

  task interrupt_tx(int which_case);
    int slot, sync_length, period;
    usb_directed_tx_seq interrupted;
    usb_directed_tx_seq recovered;
    sync_length=(env_cfg.speed==HS)?32:8;
    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    case(which_case)
      1: slot=1;               // SYNC
      3: slot=sync_length+3;   // fourth data symbol
      4: slot=sync_length+8;   // trailing stuffed zero
      default: slot=sync_length+9; // first EOP symbol
    endcase
    interrupted=usb_directed_tx_seq::type_id::create("interrupted");
    interrupted.packet_speed=env_cfg.speed;
    interrupted.bytes.push_back(8'hfc);
    fork
      interrupted.start(env.phy_ag.sequencer);
      begin
        int timeout;
        for(timeout=0;timeout<period*64+512 && vif.tx_valid!==1'b1;timeout++)
          @(negedge vif.clk);
        if(vif.tx_valid!==1'b1)
          `uvm_error("RESET_TX","Expected packet did not start before reset deadline")
        else begin
          repeat(slot*period-1) @(negedge vif.clk);
          pulse_reset();
        end
      end
    join
    recovered=usb_directed_tx_seq::type_id::create("recovered");
    recovered.packet_speed=env_cfg.speed;
    recovered.bytes.push_back(8'h55);
    recovered.start(env.phy_ag.sequencer);
    repeat (4) @(posedge vif.clk);
    if (env.tx_wire_checker.packets_checked!=1)
      `uvm_error("RESET_TX","No good TX packet following interrupted TX")
  endtask

  virtual task run_phase(uvm_phase phase);
    int which_case;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    bus_vif=env_cfg.usb_bfm_cfg.bus_vif;
    if (!$value$plusargs("RESET_CASE=%d",which_case)) which_case=0;
    wait (vif.rst_n===1'b1);
    case (which_case)
      0: pulse_reset();
      1,3,4,5: interrupt_tx(which_case);
      2,6,7,8: interrupt_rx(which_case);
      default: `uvm_fatal("RESET","RESET_CASE must be 0..8")
    endcase
    env.coverage.sample_reset_phase(env_cfg.speed,which_case);
    phase.drop_objection(this);
  endtask
endclass
