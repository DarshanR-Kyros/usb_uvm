class uart_base_test extends uvm_test;

    `uvm_component_utils(uart_base_test)

    env envh;
    serial_agt_config serial_agt_cfg;

    function new(string name="uart_test",uvm_component parent);
        super.new(name,parent);
    endfunction

    
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
       `uvm_info(get_type_name,"Build Phase of Test",UVM_LOW);
        envh = env::type_id::create("envh",this);
        serial_agt_cfg = serial_agt_config::type_id::create("serial_agt_cfg");
        if(!uvm_config_db #(virtual uart_if) :: get(this,"","vif",serial_agt_cfg.vif))
                    `uvm_fatal(get_full_name(),"cannot get vif");
        serial_agt_cfg.is_active = UVM_ACTIVE;
    uvm_config_db #(serial_agt_config) :: set(this,"*","serial_agt_config",serial_agt_cfg);  
    uvm_config_db#(bit)::set(this,"*","is_error_test",1'b0);
    endfunction

    task run_init(wls_e    wls      = WLS_8,
                  parity_e parity   = PAR_ODD,
                  stop_e   stop     = STOP_1,
                  int      div      = 27,
                  int      clk_mhz  = 50,
                  bit      fifo_en  = 1'b1,
                  bit      brk      = 1'b0,
                  osm_e    osm      = OSM_16X);
        uart_init_seq seq;
        seq              = uart_init_seq::type_id::create("init_seq");
        seq.wls          = wls;
        seq.parity       = parity;
        seq.stop         = stop;
        seq.baud_divisor = div;
        seq.clk_mhz      = clk_mhz;
        seq.fifo_en      = fifo_en;
        seq.osm          = osm;
        seq.brk          = brk;
        seq.slave        = envh.w_agt.slave_model;
        seq.start(envh.apb_agt.sqr);

    endtask

    function void end_of_elaboration_phase(uvm_phase phase);
       `uvm_info(get_type_name,"end_of_elaboration Phase of Test",UVM_LOW);    
        uvm_top.print_topology();
    endfunction

 
endclass

// ------------------tx_test-----------------
class uart_tx_test extends uart_base_test;
    `uvm_component_utils(uart_tx_test)
    function new(string name, uvm_component parent); super.new(name,parent); endfunction
    task run_phase(uvm_phase phase);
        uart_tx_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST","=== uart_tx_test ===",UVM_NONE)
        run_init();
        seq = uart_tx_seq::type_id::create("seq");
        seq.slave = envh.w_agt.slave_model;
        $display("txtest-----------------------------------------------------------------------");
        if (!seq.randomize() with {num_bytes == 100; payload[0] == 8'ha5; payload[1] == 8'hb5;
        payload[2] == 8'hc5; payload[3] == 8'hd5;
       payload[4] == 8'he5; payload[5] == 8'hf5;})
            `uvm_fatal("TEST","randomize failed")
        seq.start(envh.apb_agt.sqr);
        phase.phase_done.set_drain_time(this,5000000ns);        
        phase.drop_objection(this);
    endtask
endclass



//------------rx test -------------------

class uart_rx_test extends uart_base_test;
    `uvm_component_utils(uart_rx_test)
    function new(string name, uvm_component parent); 
        super.new(name,parent); 
    endfunction

    task run_phase(uvm_phase phase);
        uart_rx_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST","=== uart_rx_test ===",UVM_NONE)
        run_init();
	#14000;
        seq = uart_rx_seq::type_id::create("seq");
        seq.slave = envh.w_agt.slave_model;
        if (!seq.randomize() with {num_bytes == 100; payload[0] == 8'ha5; 
        payload[1] == 8'hb5;payload[2] == 8'hc5; payload[3] == 8'hd5;
        payload[4] == 8'he5; payload[5] == 8'hf5;})
            `uvm_fatal("TEST","randomize failed")
        seq.start(envh.apb_agt.sqr);
        phase.phase_done.set_drain_time(this,5000000ns);                
        phase.drop_objection(this);
    endtask
endclass

// ------------------random test--------------------

class uart_random_test extends uart_base_test;

  `uvm_component_utils(uart_random_test)

  function new(string name,
               uvm_component parent);

    super.new(name,parent);

  endfunction

  task run_phase(uvm_phase phase);

    uart_random_seq seq;

    phase.raise_objection(this);


    `uvm_info("TEST",
      "=== uart_random_test ===",
      UVM_NONE)


    //------------------------------------------------------------------
    // Create randomized sequence
    //------------------------------------------------------------------

    seq = uart_random_seq::type_id::create("seq");
    seq.slave = envh.w_agt.slave_model;


    if (!seq.randomize()) begin
      `uvm_fatal("RAND_TEST",
        "Sequence randomization failed")
    end

    //------------------------------------------------------------------
    // Start randomized traffic
    //------------------------------------------------------------------
    seq.start(envh.apb_agt.sqr);
    phase.phase_done.set_drain_time(this,7000000ns);
    phase.drop_objection(this);

  endtask

endclass


//---------------Bidir test---------------------
class uart_bidir_test extends uart_base_test;
    `uvm_component_utils(uart_bidir_test)

    function new(string name, uvm_component parent); 
    super.new(name,parent); 
    endfunction

    task run_phase(uvm_phase phase);
        uart_bidir_seq seq;
        phase.raise_objection(this);
        `uvm_info("TEST","=== uart_bidir_test ===",UVM_NONE)
        run_init();
        seq = uart_bidir_seq::type_id::create("seq");
        seq.slave = envh.w_agt.slave_model;
        if (!seq.randomize() with {num_bytes == 100;}) 
            `uvm_fatal("TEST","randomize failed")
        seq.start(envh.apb_agt.sqr);
        phase.phase_done.set_drain_time(this,5000000ns);        
        phase.drop_objection(this);
    endtask
endclass


//-------------Error test ---------------------------
class uart_error_test extends uart_base_test;
    `uvm_component_utils(uart_error_test)

    function new(string name, uvm_component parent); 
    super.new(name,parent); 
    endfunction

    virtual function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    uvm_config_db#(bit)::set(this,"*","is_error_test",1'b1);
    endfunction

    task run_phase(uvm_phase phase);
        uart_error_seq::err_e errs[] =
            '{uart_error_seq::ERR_PARITY,
              uart_error_seq::ERR_FRAMING,
              uart_error_seq::ERR_BREAK,
              uart_error_seq::ERR_OVERRUN};
        phase.raise_objection(this);
        `uvm_info("TEST","=== uart_error_test ===",UVM_NONE)
        run_init();
        foreach (errs[i]) begin
            uart_error_seq seq;
            seq = uart_error_seq::type_id::create($sformatf("err_%0d",i));
            seq.slave = envh.w_agt.slave_model;
            seq.err_type = errs[i];
            seq.start(envh.apb_agt.sqr);

        end
        phase.phase_done.set_drain_time(this,500000ns);                        
        phase.drop_objection(this);
    endtask
endclass

//-------------fifo test---------------------
class uart_fifo_test extends uart_base_test;
    `uvm_component_utils(uart_fifo_test)

    function new(string name, uvm_component parent); 
    super.new(name,parent); 
    endfunction

    task run_phase(uvm_phase phase);
        uart_fifo_seq::fifo_mode_e modes[] ='{uart_fifo_seq::FILL_TX,uart_fifo_seq::RX_FIFO_FULL,uart_fifo_seq::RX_OVERFLOW};
        phase.raise_objection(this);
        `uvm_info("TEST","=== uart_fifo_test ===",UVM_NONE)
        run_init();
        foreach (modes[i]) begin
            uart_fifo_seq seq;
            seq = uart_fifo_seq::type_id::create($sformatf("fifo_%0d",i));
            seq.slave = envh.w_agt.slave_model;
            seq.mode  = modes[i];
            seq.start(envh.apb_agt.sqr);
        end
         phase.drop_objection(this);
    endtask
endclass

//--------Loopback test-----------------

class uart_loopback_test extends uart_base_test;
  `uvm_component_utils(uart_loopback_test)

  function new(string name, uvm_component parent);
    super.new(name,parent);
  endfunction

  task run_phase(uvm_phase phase);
    uart_loopback_seq seq;

    phase.raise_objection(this);
    phase.phase_done.set_drain_time(this, 5_000_000ns);

    `uvm_info("TEST","=== uart_loopback_test ===",UVM_NONE)

    run_init();

    seq = uart_loopback_seq::type_id::create("seq");
    seq.slave = envh.w_agt.slave_model;

    if (!seq.randomize() with { num_bytes == 8; })
      `uvm_fatal("TEST","randomize failed")

      seq.start(envh.apb_agt.sqr);


    phase.drop_objection(this);
  endtask
endclass

//-----------Stress test-------------------

class uart_stress_test extends uart_base_test;
    `uvm_component_utils(uart_stress_test)
    function new(string name, uvm_component parent); super.new(name,parent); endfunction
    task run_phase(uvm_phase phase);
        wls_e    wls_list[]    = '{WLS_5,WLS_6,WLS_7,WLS_8};
        parity_e parity_list[] = '{PAR_NONE,PAR_ODD,PAR_EVEN};
        stop_e   stop_list[]   = '{STOP_1,STOP_2};
        osm_e    osm_list[]    = '{OSM_16X,OSM_13X};
        int     div_list[] = '{27,81,54,163,326};
        bit     fifo_list[] =  '{0,1};
        phase.raise_objection(this);
        `uvm_info("TEST","=== uart_stress_test ===",UVM_NONE)
        foreach (div_list[d]) begin
        foreach (osm_list[o]) begin
        foreach (fifo_list[f]) begin        
        foreach (wls_list[w]) begin
            foreach (parity_list[p]) begin
            foreach (stop_list[s]) begin
                uart_bidir_seq seq;
                `uvm_info("STRESS", $sformatf("--- Iteration WLS=%s PAR=%s STOP=%s ---",
                           wls_list[w].name(), parity_list[p].name(),stop_list[s].name()), UVM_NONE)
                run_init(.wls(wls_list[w]),.parity(parity_list[p]),.div(div_list[d]),.osm(osm_list[o]),.fifo_en(fifo_list[f]),.stop(stop_list[s]));
                begin
                realtime drain_time;
                drain_time = envh.w_agt.slave_model.bit_period_ns * 1 * 2;
                `uvm_info("STRESS",
                    $sformatf("Waiting %.0fns for RXD drain before re-init",
                               drain_time), UVM_HIGH)
                #(drain_time);
                end
                seq = uart_bidir_seq::type_id::create($sformatf("s_w%0d_p%0d s%0d",w,p,s));
                seq.slave = envh.w_agt.slave_model;
                if (!seq.randomize() with {num_bytes==8;}) `uvm_fatal("TEST","rand failed")
                seq.start(envh.apb_agt.sqr);
                end
                end
               end
            end
            end
        end
        phase.phase_done.set_drain_time(this,5000000ns);                
        phase.drop_objection(this);
    endtask
endclass
