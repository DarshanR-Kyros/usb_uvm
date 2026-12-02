// FS/LS dribble: last whole byte remains valid, partial trailing bits set
// rx_align_err; ALIGN_IN_RXERROR=0 leaves RxError clear by default.
class usb_phy_alignment_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_alignment_test)
  function new(string name="usb_phy_alignment_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
  virtual task run_phase(uvm_phase phase);
    usb_slave_packet_seq packet;
    int period;
    int old_eop,old_align,old_error;
    phase.raise_objection(this);
    wait(env_cfg.phy_cfg.vif.rst_n===1'b1);

    period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
    env.scoreboard.require_expected_rx=1;
    env.scoreboard.expect_align_err=1;
    repeat(period*10) @(posedge env_cfg.phy_cfg.vif.clk);
    for(int bits=1;bits<=7;bits++) begin
      packet=usb_slave_packet_seq::type_id::create($sformatf("dribble_%0d",bits));
      packet.packet_speed=env_cfg.speed;
      if(env_cfg.speed!=HS && bits<=6) packet.dribble_bits=bits;
      else begin
        packet.partial_bit_count=bits;
        packet.partial_value=0;
      end
      packet.payload.push_back(8'h2d);
      packet.payload.push_back(8'h00); // Last bit zero clears stuffing run.
      old_eop=env.scoreboard.rx_eop_count;
      old_align=env.scoreboard.rx_align_error_count;
      old_error=env.scoreboard.rx_error_count;
      packet.start(env.usb_ag.sequencer);
      for(int t=0;t<period*15+512 && env.scoreboard.rx_eop_count==old_eop;t++)
        @(posedge env_cfg.phy_cfg.vif.clk);
      // T_END reports the final alignment status after the last byte token.
      for(int t=0;t<32 && env.scoreboard.rx_align_error_count==old_align;t++)
        @(posedge env_cfg.phy_cfg.vif.clk);
      if(env.scoreboard.rx_eop_count!=old_eop+1 ||
         env.scoreboard.rx_align_error_count!=old_align+1 ||
         env.scoreboard.rx_error_count!=old_error)
        `uvm_error("ALIGN",$sformatf(
          "dribble=%0d expected one intact packet and one alignment status without RxError; observed EOP=%0d align=%0d error=%0d",
          bits,env.scoreboard.rx_eop_count-old_eop,
          env.scoreboard.rx_align_error_count-old_align,
          env.scoreboard.rx_error_count-old_error))
      repeat(period*8) @(posedge env_cfg.phy_cfg.vif.clk);
    end
    phase.drop_objection(this);
  endtask
endclass
