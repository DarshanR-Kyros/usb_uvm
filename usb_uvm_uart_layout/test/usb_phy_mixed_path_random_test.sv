// PHY-21: mixed TX/RX, line fault, reset and speed changes.
class usb_phy_mixed_path_random_test extends usb_phy_base_test;
  `uvm_component_utils(usb_phy_mixed_path_random_test)
  function new(string name="usb_phy_mixed_path_random_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction

  virtual task run_phase(uvm_phase phase);
    virtual usb_phy_if #(8) vif;
    usb_directed_tx_seq tx;
    usb_slave_packet_seq bad;
    byte unsigned data[$];
    int unsigned count,selected,action,period;
    int old_bytes,old_eop,old_packets,old_line;
    phase.raise_objection(this);
    vif=env_cfg.phy_cfg.vif;
    wait(vif.rst_n===1'b1);
    count=36;
    void'($value$plusargs("MIXED_ITERATIONS=%d",count));
    for(int n=0;n<count;n++) begin
      if(!std::randomize(selected,action) with {
        selected inside {[0:2]}; action inside {[0:5]};
      }) `uvm_fatal("PHY21","Mixed traffic randomization failed")
      if(vif.tx_valid || vif.RxActive || env_cfg.usb_bfm_cfg.bus_vif.device_oe)
        `uvm_fatal("PHY21","Cannot change speed before quiescence")
      @(negedge vif.clk);
      env_cfg.set_speed(speed_t'(selected));
      vif.usb_speed=speed_t'(selected);
      period=env_cfg.usb_bfm_cfg.default_bit_time_cycles;
      repeat(period*12+88) @(posedge vif.clk);
      data.delete();
      data.push_back(8'h2d); data.push_back(byte'($urandom));
      if(action==0) begin
        tx=usb_directed_tx_seq::type_id::create($sformatf("tx_%0d",n));
        tx.packet_speed=env_cfg.speed;
        tx.bytes=data;
        old_packets=env.tx_wire_checker.packets_checked;
        tx.start(env.phy_ag.sequencer);
        for(int t=0;t<period*20+512 && env.tx_wire_checker.packets_checked==old_packets;t++)
          @(posedge vif.clk);
        if(env.tx_wire_checker.packets_checked!=old_packets+1)
          `uvm_error("PHY21",$sformatf("iteration=%0d speed=%s missing TX packet",n,env_cfg.speed.name()))
      end else begin
        if(action==2) begin
          bad=usb_slave_packet_seq::type_id::create($sformatf("fault_%0d",n));
          bad.packet_speed=env_cfg.speed;
          bad.payload=data;
          bad.score_packet=0;
          bad.inject_se1=1;
          bad.inject_se1_after_byte=0;
          env.scoreboard.require_expected_rx=0;
          env.scoreboard.expect_line_err=1;
          env.scoreboard.expect_rx_error=1;
          old_line=env.scoreboard.rx_line_error_count;
          bad.start(env.usb_ag.sequencer);
          for(int t=0;t<period*30+512 && env.scoreboard.rx_line_error_count==old_line;t++)
            @(posedge vif.clk);
          if(env.scoreboard.rx_line_error_count!=old_line+1)
            `uvm_error("PHY21",$sformatf("iteration=%0d speed=%s missing line-error indication",n,env_cfg.speed.name()))
          repeat(period*12+88) @(posedge vif.clk);
          env.scoreboard.expect_line_err=0;
          env.scoreboard.expect_rx_error=0;
        end else if(action==3) begin
          @(negedge vif.clk);vif.rst_n=0;
          repeat(10) @(negedge vif.clk);
          if(vif.RxValid!==0 || vif.RxActive!==0 || vif.tx_valid!==0)
            `uvm_error("PHY21","Active output observed during reset")
          vif.rst_n=1;
          repeat(period*12+88) @(posedge vif.clk);
        end else if(action==4) begin
          tx=usb_directed_tx_seq::type_id::create($sformatf("reset_tx_%0d",n));
          tx.packet_speed=env_cfg.speed;
          tx.bytes.push_back(8'hff);
          fork
            tx.start(env.phy_ag.sequencer);
            begin
              int timeout;
              for(timeout=0;timeout<period*50+512 && vif.tx_valid!==1'b1;timeout++)
                @(negedge vif.clk);
              if(vif.tx_valid!==1'b1)
                `uvm_error("PHY21_RESET","TX did not start before reset deadline")
              else begin
                repeat($urandom_range(1,0)*period) @(negedge vif.clk);
                vif.rst_n=0;
                repeat(10) @(negedge vif.clk);
                vif.rst_n=1;
              end
            end
          join
          repeat(period*12+88) @(posedge vif.clk);
        end else if(action==5) begin
          bad=usb_slave_packet_seq::type_id::create($sformatf("reset_rx_%0d",n));
          bad.packet_speed=env_cfg.speed;
          bad.score_packet=0;
          repeat(20) bad.payload.push_back(8'h2d);
          env.scoreboard.require_expected_rx=0;
          fork
            bad.start(env.usb_ag.sequencer);
            begin
              int timeout;
              for(timeout=0;timeout<period*20+512 && env_cfg.usb_bfm_cfg.bus_vif.device_oe!==1'b1;timeout++)
                @(negedge vif.clk);
              if(env_cfg.usb_bfm_cfg.bus_vif.device_oe!==1'b1)
                `uvm_error("PHY21_RESET","Peer RX traffic did not start before reset deadline")
              else begin
                repeat((2+$urandom_range(8,0))*period) @(negedge vif.clk);
                vif.rst_n=0;
                repeat(10) @(negedge vif.clk);
                vif.rst_n=1;
              end
            end
          join
          repeat(period*12+88) @(posedge vif.clk);
        end
        env.scoreboard.require_expected_rx=1;
        old_bytes=env.scoreboard.rx_byte_count;
        old_eop=env.scoreboard.rx_eop_count;
        env.usb_ag.send_packet(data);
        for(int t=0;t<period*25+512 && env.scoreboard.rx_eop_count==old_eop;t++)
          @(posedge vif.clk);
        if(env.scoreboard.rx_eop_count!=old_eop+1 ||
           env.scoreboard.rx_byte_count!=old_bytes+data.size())
          `uvm_error("PHY21",$sformatf("iteration=%0d speed=%s action=%0d expected bytes=%0d EOP=1 observed bytes=%0d EOP=%0d",
            n,env_cfg.speed.name(),action,data.size(),env.scoreboard.rx_byte_count-old_bytes,
            env.scoreboard.rx_eop_count-old_eop))
      end
      env.coverage.sample_mixed(env_cfg.speed,action);
      repeat(period*12+88) @(posedge vif.clk);
    end
    phase.drop_objection(this);
  endtask
endclass
