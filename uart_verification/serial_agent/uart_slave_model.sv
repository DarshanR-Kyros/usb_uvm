class uart_slave_model extends uvm_component;
    `uvm_component_utils(uart_slave_model)

    // Analysis ports
 
    // Frames decoded from UART1 TXD (DUT transmitting to slave)
    uvm_analysis_port #(serial_seq_item) txd_rcvd_ap;
    // Frames this slave drives onto UART1 RXD  (slave transmitting to DUT)
    uvm_analysis_port #(serial_seq_item) rxd_sent_ap;
serial_agt_config w_cfg;
 
    // Virtual interface
    virtual uart_if vif;
 
    
    // Protocol configuration
    wls_e     cfg_wls      = WLS_8;      // Word length
    parity_e  cfg_parity   = PAR_NONE;   // Parity mode
    stop_e    cfg_stop     = STOP_1;     // Stop bits
    osm_e     cfg_osm      = OSM_16X;    // Over-sampling mode
    int       cfg_divisor  = 27;         // Matches DLL/DLH programmed in UART1
    int       cfg_clk_mhz  = 50;         // UART1 input clock in MHz
                                          // bit_period = divisor*osm / clk_MHz ns
  
    // Internal
    realtime   bit_period_ns;            // Recomputed whenever set_baud() is called
    realtime   half_period_ns;
    realtime   bclk_period_ns;
 
    // Slave RX buffer - bytes decoded from UART1 TXD
    bit [7:0]  slave_rx_buf[$];
 
    // Slave TX queue - frames to drive onto UART1 RXD
    serial_seq_item  slave_tx_q[$];
 
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
 
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        txd_rcvd_ap = new("txd_rcvd_ap", this);
        rxd_sent_ap = new("rxd_sent_ap",  this);
 
    endfunction

    function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    vif = w_cfg.vif;
    endfunction
 

   // function void start_of_simulation_phase(uvm_phase phase);
  //  endfunction
  
  task run_phase(uvm_phase phase);
        recalc_bit_period();  
        vif.rxd = 1'b1;  // idle high (Mark state)
        @(posedge vif.clk iff vif.rst === 1'b1);
        repeat(5) @(posedge vif.clk);

        fork
            drive_rxd_forever();   // Thread 1: slave 2 UART1 (drives  RXD)
            decode_txd_forever();  // Thread 2: UART1 2 slave (samples TXD)
        join
    endtask
    
    //=========================================================================
    // THREAD 1: drive_rxd_forever
    // Waits for slave_tx_q to have data (pushed by sequences via send_byte())
    // Pops one item and serialises it onto vif.rxd using real-time delays.
    //=========================================================================
    task drive_rxd_forever();
        $display("started driving through slave model");    
        forever begin
            serial_seq_item item;
            // Block until sequence queues something
            wait (slave_tx_q.size() > 0);
            item = slave_tx_q.pop_front();

             // Notify scoreboard: this frame was driven onto RXD
            $display("writing rx data into tlm fifo %0h",item.data);            
            rxd_sent_ap.write(item);
            // Serialise the frame onto RXD
            drive_one_frame(item);
        $display("waiting in slave model");                
           
            `uvm_info("SLAVE_MDL",
                $sformatf("RXD drove ? UART1 : %s", item.convert2string()),
                UVM_MEDIUM)
        end
    endtask : drive_rxd_forever
 
    // drive_one_frame : serialise one UART frame onto vif.rxd
    task drive_one_frame(serial_seq_item item);
        int      nbits   = get_nbits(item.wls);
        realtime bperiod = bit_period_ns;
            `uvm_info("PERIOD_USED_DRIVING", $sformatf("Using bperiod=%0f  at time=%0t",bperiod, $time),UVM_LOW) 
        // BREAK: hold low for more than one full character time
        if (item.inj_break) begin
            vif.rxd = 1'b0;
            #(bperiod * (nbits + 4));
            vif.rxd = 1'b1;
            #(bperiod);
            $display("break injected");
            return;
        end
        $display("sending start bit in slave model");                
 
        // START bit (always logic 0)
        vif.rxd = 1'b0;
        #(bperiod);
        $display("sending data bit in slave model");                
    $display(" %0b data  in slave model", item.data);
 
        // DATA bits - LSB first
        for (int i = 0; i < nbits; i++) begin
            vif.rxd = item.data[i];
    $display("sent %0b data bit in slave model at time %t", item.data[i],$time);            
            #(bperiod);
        end
        $display("sending parity bit in slave model");                
 
        // PARITY bit - to inject parity error
        if (item.parity != PAR_NONE) begin
            bit p = calc_parity(item.data, item.parity, item.wls);
            if (item.inj_parity_err) 
                p = ~p;  // flip one bit ? parity error
            vif.rxd = p;
            #(bperiod);
        end
        $display("sending stop bit in slave model");                
 
        // STOP bit(s) - drive 0 to inject framing error
        vif.rxd = (item.inj_framing_err) ? 1'b0 : 1'b1;
        $display("framing enable = %0b",item.inj_framing_err);
        #(get_stop_duration_ns(item.wls, item.stop));        
        
        // Return to idle + brief inter-frame gap
        vif.rxd = 1'b1;
        #(bperiod * 1);
    endtask : drive_one_frame
 
    //=========================================================================
    // THREAD 2: decode_txd_forever
    // Monitors vif.txd for START bit, samples all data/parity/stop bits,
    // reports decoded frame to scoreboard via txd_rcvd_ap.
    //=========================================================================
    task decode_txd_forever();
        forever begin
            serial_seq_item item;
            realtime bperiod ;
            realtime hperiod ;
            `uvm_info("PERIOD_USED1", $sformatf("Using bperiod=%0f hperiod=%0f at time=%0t",bperiod, hperiod, $time),UVM_LOW)
            `uvm_info("SLAVE_RX",$sformatf("waiting for Start bit to be detected on DUT TXD at time %0t, txd=%0b", $time, vif.txd),UVM_LOW)
 
            // Wait for falling edge on TXD (START bit)
            @(negedge vif.txd);
            bperiod = bit_period_ns;
            hperiod = half_period_ns;
            `uvm_info("SLAVE_RX",$sformatf("Start bit detected on DUT TXD at time %0t, txd=%0b", $time, vif.txd),UVM_LOW)
            `uvm_info("PERIOD_USED2", $sformatf("Using bperiod=%0f hperiod=%0f at time=%0t",bperiod, hperiod, $time),UVM_LOW)
 
            item     = serial_seq_item::type_id::create("txd_frame");
            item.dir = DIR_DUT_TO_SLAVE;
 
            // Sample at mid-bit to confirm valid START
            #(hperiod);
            `uvm_info("START_CHECK",$sformatf("After half bit: txd=%0b hperiod=%0t bperiod=%0t time=%0t",vif.txd, hperiod, bperiod, $time),UVM_LOW)
            if (vif.txd !== 1'b0) begin
                `uvm_warning("SLAVE_MDL","Glitch on TXD - not valid START, ignored")
                continue;
            end
 
            begin : decode_block
                wls_e    w = cfg_wls;
                parity_e p = cfg_parity;
                int      n = get_nbits(w);
                bit [7:0] d = 8'h00;
                $display("No of wls bits =%d",n);
                // Sample DATA bits at mid-bit of each bit-period
                for (int i = 0; i < n; i++) begin
                    #(bperiod);
                    d[i] = vif.txd;
                    `uvm_info("SLAVE_RX",$sformatf("Sampled bit[%0d] = %0b at time %0t", i, vif.txd, $time), UVM_LOW)
                end
                item.data   = d;
                item.wls    = w;
                item.parity = p;
                item.stop   = cfg_stop;
 
                // Sample optional PARITY bit
                if (p != PAR_NONE) begin
                    bit rx_par, exp_par;
                    #(bperiod);
                    rx_par  = vif.txd;
                    exp_par = calc_parity(d, p, w);
                    if (rx_par !== exp_par) begin
                        item.inj_parity_err = 1'b1;
                        `uvm_info("SLAVE_MDL",
                            $sformatf("PE on TXD: data=0x%02h got=%0b exp=%0b",
                                       d, rx_par, exp_par), UVM_MEDIUM)
                    end
                end
 
                // Sample STOP bit
             //   #(bperiod);
             #(get_stop_duration_ns(w, cfg_stop));
                if (vif.txd !== 1'b1) begin
                    item.inj_framing_err = 1'b1;
                    `uvm_warning("SLAVE_MDL",
                        $sformatf("FE on TXD: data=0x%02h STOP=0", d))
                end
                end : decode_block

            
             `uvm_info("SLAVE_RX",$sformatf("Writing decoded frame to analysis port: data=0x%0h", item.data), UVM_LOW)
            // Report decoded frame to scoreboard
            txd_rcvd_ap.write(item);
            `uvm_info("SLAVE_MDL",
                $sformatf("TXD decoded - UART1 : %s", item.convert2string()),
                UVM_MEDIUM)
        end
    endtask : decode_txd_forever

    
    // Methods called by sequences
 
    // Queue one byte for transmission to UART1 RXD
    function void send_byte(
        bit [7:0] data,
        bit       pe  = 0,   // 1 = inject parity error
        bit       fe  = 0,   // 1 = inject framing error
        bit       brk = 0    // 1 = inject BREAK condition
    );
        serial_seq_item it;
        it = serial_seq_item::type_id::create("slv_tx_item");
        it.data            = data;
        it.wls             = cfg_wls;
        it.parity          = cfg_parity;
        it.stop            = cfg_stop;
        it.dir             = DIR_SLAVE_TO_DUT;
        it.inj_parity_err  = pe;
        it.inj_framing_err = fe;
        it.inj_break       = brk;
        slave_tx_q.push_back(it);
    endfunction : send_byte
 
    // Queue multiple bytes at once
    function void send_bytes(bit [7:0] bytes[]);
        foreach (bytes[i]) send_byte(bytes[i]);
    endfunction
 
    
    // Configuration API  called from uart_init_seq
    function void set_baud(int divisor, int clk_mhz, osm_e osm = OSM_16X);
        cfg_divisor = divisor;
        cfg_clk_mhz = clk_mhz;
        cfg_osm     = osm;
        recalc_bit_period();
        `uvm_info("SLAVE_MDL",
            $sformatf("Baud: divisor=%0d clk=%0dMHz osm=%s ? %.3f ns/bit",
                       divisor, clk_mhz, osm.name(), bit_period_ns), UVM_MEDIUM)
    endfunction
 
    function void set_protocol(wls_e w, parity_e p, stop_e s);
        cfg_wls    = w;
        cfg_parity = p;
        cfg_stop   = s;
        `uvm_info("SLAVE_MDL",
            $sformatf("Protocol: WLS=%s PAR=%s STOP=%s",
                       w.name(), p.name(), s.name()), UVM_MEDIUM)
    endfunction
 
    // Internal helpers
    function void recalc_bit_period();
        real osm_val = (cfg_osm == OSM_16X) ? 16.0 : 13.0;
        bclk_period_ns = (real'(cfg_divisor) * 1000.0) / real'(cfg_clk_mhz);
        
        bit_period_ns  = bclk_period_ns * osm_val;
        half_period_ns = bit_period_ns / 2.0;
        `uvm_info("SLAVE_MDL",
            $sformatf("Baud: divisor=%0d clk=%0dMHz osm=%s ? %.3f ns/bit",
                       cfg_divisor, cfg_clk_mhz, cfg_osm.name(), bit_period_ns), UVM_MEDIUM)
     endfunction
 
    function int get_nbits(wls_e w);
        case (w)
            WLS_5: return 5; WLS_6: return 6;
            WLS_7: return 7; WLS_8: return 8;
            default: return 8;
        endcase
    endfunction
 
    // Compute expected parity bit per UART spec Table 3-9
    function bit calc_parity(bit [7:0] data, parity_e p, wls_e wls=WLS_8);
        bit [7:0] masked;    
        bit xr;

        case (wls)
        WLS_5 : masked = data & 8'h1F;   // bits [4:0] only
        WLS_6 : masked = data & 8'h3F;   // bits [5:0] only
        WLS_7 : masked = data & 8'h7F;   // bits [6:0] only
        WLS_8 : masked = data & 8'hFF;   // bits [7:0] all
        default: masked = data & 8'hFF;
        endcase

        xr = ^masked;
        case (p)
            PAR_ODD:   return ~xr;   // odd: total 1s is odd
            PAR_EVEN:  return  xr;   // even: total 1s is even
            PAR_MARK:  return 1'b1;  // stick 1
            PAR_SPACE: return 1'b0;  // stick 0
            default:   return 1'b0;
        endcase
    endfunction

    function realtime get_stop_duration_ns(wls_e w, stop_e s);
    int  bclk_cycles;
    int  osm_int = (cfg_osm == OSM_16X) ? 16 : 13;

    if (s == STOP_1) begin
        bclk_cycles = osm_int;
    end else begin
        // STOP_2 selected
        if (w == WLS_5) begin
            // 1.5 stop bits — half-bit portion is RTL-defined, not a
            // generic formula. Hardcode both modes explicitly per RTL.
            bclk_cycles = (cfg_osm == OSM_16X) ? 24 : 19;
        end else begin
            // Full 2 stop bits for WLS_6/7/8
            bclk_cycles = osm_int * 2;
        end
    end

    return bclk_cycles * bclk_period_ns;
    endfunction : get_stop_duration_ns
    
    endclass : uart_slave_model
