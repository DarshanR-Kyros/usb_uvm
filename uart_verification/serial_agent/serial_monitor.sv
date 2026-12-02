class serial_monitor extends uvm_driver;
`uvm_component_utils(serial_monitor)

serial_agt_config w_cfg;

virtual uart_if vif;
uart_slave_model slave_ref;

// ap_txd : frames observed on TXD (UART1 transmitting)
uvm_analysis_port #(serial_seq_item)ap_txd;

// ap_rxd : frames observed on RXD (slave driving toward UART1)
uvm_analysis_port #(serial_seq_item)ap_rxd;

function new (string name ="serial_monitor", uvm_component parent);
super.new(name,parent);
endfunction

function void build_phase (uvm_phase phase);
super.build_phase(phase);
ap_txd = new("ap_txd", this);
ap_rxd = new("ap_rxd", this);
endfunction

function void connect_phase(uvm_phase phase);
super.connect_phase(phase);
vif = w_cfg.vif;
endfunction

task run_phase(uvm_phase phase);
        @(posedge vif.clk iff vif.rst === 1'b1);
        fork
            observe_txd();
            observe_rxd();
            monitor_baud_rate();
        join
    endtask
 
    //-------------------------------------------------------------------------
    task observe_txd();
        forever begin
            serial_seq_item item;
            realtime bp = (slave_ref != null) ? slave_ref.bit_period_ns  : 208.0;
            realtime hp = (slave_ref != null) ? slave_ref.half_period_ns : 104.0;
            @(negedge vif.txd);
            item = serial_seq_item::type_id::create("mon_txd");
            item.dir = DIR_DUT_TO_SLAVE;
            #(hp);
            if (vif.txd !== 1'b0) continue;
            begin
                wls_e    w = (slave_ref!=null) ? slave_ref.cfg_wls    : WLS_8;
                parity_e p = (slave_ref!=null) ? slave_ref.cfg_parity : PAR_NONE;
                int      n = (slave_ref!=null) ? slave_ref.get_nbits(w) : 8;
                bit [7:0] d;
                for (int i=0; i<n; i++) begin #(bp); d[i]=vif.txd; end
                item.data=d; item.wls=w; item.parity=p; item.stop=STOP_1;
                if (p != PAR_NONE) begin
                    bit rp, ep;
                    #(bp); rp=vif.txd;
                    ep=(slave_ref!=null) ? slave_ref.calc_parity(d,p,w) : rp;
                    item.inj_parity_err = (rp!==ep);
                end
                #(bp);
                item.inj_framing_err = (vif.txd!==1'b1);
            end
            `uvm_info("SER_MON",$sformatf("TXD: %s",item.convert2string()),UVM_HIGH)
            ap_txd.write(item);
        end
    endtask
 
    //-------------------------------------------------------------------------
    task observe_rxd();
        forever begin
            serial_seq_item item;
            realtime bp = (slave_ref!=null) ? slave_ref.bit_period_ns  : 208.0;
            realtime hp = (slave_ref!=null) ? slave_ref.half_period_ns : 104.0;
            @(negedge vif.rxd);
            item = serial_seq_item::type_id::create("mon_rxd");
            item.dir = DIR_SLAVE_TO_DUT;
            #(hp);
            if (vif.rxd !== 1'b0) continue;
            begin
                wls_e    w = (slave_ref!=null) ? slave_ref.cfg_wls    : WLS_8;
                parity_e p = (slave_ref!=null) ? slave_ref.cfg_parity : PAR_NONE;
                int      n = (slave_ref!=null) ? slave_ref.get_nbits(w) : 8;
                bit [7:0] d;
                for (int i=0; i<n; i++) begin #(bp); d[i]=vif.rxd; end
                item.data=d; item.wls=w; item.parity=p; item.stop=STOP_1;
                if (p != PAR_NONE) #(bp);
                #(bp);
                item.inj_framing_err = (!item.inj_break && vif.rxd!==1'b1);
            end
            `uvm_info("SER_MON",$sformatf("RXD: %s",item.convert2string()),UVM_HIGH)
            ap_rxd.write(item);
        end
    endtask

// BAUD RATE MONITOR (FIXED)
task monitor_baud_rate();
    realtime t_prev_txd = 0, t_curr_txd;
    realtime t_prev_rxd = 0, t_curr_rxd;

    fork
        // ---- TXD baud measurement ----
        forever begin
            @(vif.txd);
            t_curr_txd = $realtime;
            if (t_prev_txd != 0)
                check_edge_gap("TXD", t_curr_txd - t_prev_txd);
            t_prev_txd = t_curr_txd;
        end

        // ---- RXD baud measurement ----
        forever begin
            @(vif.rxd);
            t_curr_rxd = $realtime;
            if (t_prev_rxd != 0)
                check_edge_gap("RXD", t_curr_rxd - t_prev_rxd);
            t_prev_rxd = t_curr_rxd;
        end
    join
endtask : monitor_baud_rate

// check_edge_gap : 
task check_edge_gap(string label, realtime gap);
    realtime expected_period;
    int      n_bits;
    realtime per_bit_measured;
    real     error_pct;

    expected_period = (slave_ref != null) ? slave_ref.bit_period_ns : 0;
    if (expected_period <= 0) return;

    // Number of bit periods spanned by this gap (rounded to nearest int)
    n_bits = int'($floor((gap / expected_period) + 0.5));
    if (n_bits < 1) n_bits = 1;   // glitch guard

    per_bit_measured = gap / n_bits;
    error_pct = ((per_bit_measured - expected_period) / expected_period) * 100.0;

    `uvm_info("BAUD_MON",
        $sformatf("%s: gap=%.2fns spans=%0d bit(s) per_bit=%.2fns expected=%.2fns err=%.2f%%",
                   label, gap, n_bits, per_bit_measured, expected_period, error_pct),
        UVM_MEDIUM)

  /*  if ($abs(error_pct) > 5.0)
        `uvm_warning("BAUD_MON",
            $sformatf("%s baud timing deviation %.2f%% exceeds 5%% tolerance!",
                       label, error_pct))*/
endtask : check_edge_gap

endclass
