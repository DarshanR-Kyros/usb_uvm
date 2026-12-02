class env extends uvm_env;
`uvm_component_utils(env)

uart_sb u_sb;
uart_cov coverage;
serial_agent w_agt;
serial_agt_config serial_agt_cfg;
apb_agent apb_agt;

function new (string name="uart_env", uvm_component parent);
super.new(name,parent);
endfunction

function void build_phase(uvm_phase phase);
super.build_phase(phase);
w_agt = serial_agent::type_id::create("w_agt",this);
apb_agt = apb_agent::type_id::create("apb_agt",this);
u_sb = uart_sb::type_id::create("u_sb",this);
coverage = uart_cov::type_id::create("coverage",this);

endfunction

   function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        // -- APB monitor -> scoreboard + coverage -------------------------
        apb_agt.mon.ap_port.connect(u_sb.apb_fifo.analysis_export);
        apb_agt.mon.ap_port.connect(coverage.apb_imp);

        // -- Serial slave_model -> scoreboard -----------------------------
        w_agt.slave_model.txd_rcvd_ap.connect(u_sb.txd_fifo.analysis_export);
        w_agt.slave_model.rxd_sent_ap.connect(u_sb.rxd_fifo.analysis_export);

        // -- Serial slave_model -> coverage -----------------------------
        w_agt.w_mn.ap_txd.connect(coverage.txd_imp);
        w_agt.w_mn.ap_rxd.connect(coverage.rxd_imp);
  
    endfunction
endclass
