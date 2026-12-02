class uart_cov extends uvm_component;

  `uvm_component_utils(uart_cov)

  `uvm_analysis_imp_decl(_apb)
  `uvm_analysis_imp_decl(_txd)
  `uvm_analysis_imp_decl(_rxd)

    uvm_analysis_imp_apb #(apb_tx,    uart_cov) apb_imp;
    uvm_analysis_imp_txd #(serial_seq_item, uart_cov) txd_imp;
    uvm_analysis_imp_rxd #(serial_seq_item, uart_cov) rxd_imp;
    apb_tx    cur_apb;
    serial_seq_item cur_serial;

    covergroup cg_apb_ops;
        cp_addr : coverpoint cur_apb.paddr {
            bins thr_rbr={ADDR_THR}; 
            bins fcr_iir={ADDR_FCR}; 
            bins lcr={ADDR_LCR};
            bins lsr={ADDR_LSR};
                                           }
        cp_rw   : coverpoint cur_apb.pwrite { bins rd={0}; bins wr={1}; }
        cx_reg_rw : cross cp_addr, cp_rw;
    endgroup

covergroup cg_lcr_config;
        cp_wls  : coverpoint cur_apb.pwdata[1:0]
                  iff (cur_apb.paddr==ADDR_LCR && cur_apb.pwrite && !cur_apb.pwdata[7]) {
                  bins wls5={2'b00}; 
                  bins wls6={2'b01};
                  bins wls7={2'b10}; 
                  bins wls8={2'b11}; }

        cp_pen  : coverpoint cur_apb.pwdata[3]
                  iff (cur_apb.paddr==ADDR_LCR && cur_apb.pwrite && !cur_apb.pwdata[7]) {
                  bins off={0}; 
                  bins on={1}; }

        cp_eps  : coverpoint cur_apb.pwdata[4]
                  iff (cur_apb.paddr==ADDR_LCR && cur_apb.pwrite && !cur_apb.pwdata[7]) {
                  bins odd={0}; 
                  bins even={1}; }

        cp_stb  : coverpoint cur_apb.pwdata[2]
                  iff (cur_apb.paddr==ADDR_LCR && cur_apb.pwrite && !cur_apb.pwdata[7]) {
                  bins one={0}; 
                  bins two={1}; }

        cx_wls_pen : cross cp_wls, cp_pen;
    endgroup

covergroup cg_fcr_config;
        cp_en   : coverpoint cur_apb.pwdata[0]
                  iff (cur_apb.paddr==ADDR_FCR && cur_apb.pwrite) {
                  bins dis={0}; 
                  bins en={1}; }

         endgroup

covergroup cg_lsr_flags;
        cp_dr   : coverpoint cur_apb.prdata[LSR_DR]
                  iff (cur_apb.paddr==ADDR_LSR && !cur_apb.pwrite) { 
                    bins n={0}; 
                    bins y={1}; }

        cp_oe   : coverpoint cur_apb.prdata[LSR_OE]
                  iff (cur_apb.paddr==ADDR_LSR && !cur_apb.pwrite) { 
                    bins n={0}; 
                    bins y={1}; }
                    
        cp_pe   : coverpoint cur_apb.prdata[LSR_PE]
                  iff (cur_apb.paddr==ADDR_LSR && !cur_apb.pwrite) { 
                    bins n={0}; 
                    bins y={1}; }

        cp_fe   : coverpoint cur_apb.prdata[LSR_FE]
                  iff (cur_apb.paddr==ADDR_LSR && !cur_apb.pwrite) { 
                    bins n={0}; 
                    bins y={1}; }

        cp_bi   : coverpoint cur_apb.prdata[LSR_BI]
                  iff (cur_apb.paddr==ADDR_LSR && !cur_apb.pwrite) { 
                    bins n={0}; 
                    bins y={1}; }

        cp_thre : coverpoint cur_apb.prdata[LSR_THRE]
                  iff (cur_apb.paddr==ADDR_LSR && !cur_apb.pwrite) { 
                    bins n={0}; 
                    bins y={1}; }

        cp_temt : coverpoint cur_apb.prdata[LSR_TEMT]
                  iff (cur_apb.paddr==ADDR_LSR && !cur_apb.pwrite) { 
                    bins n={0}; 
                    bins y={1}; }

    endgroup

    //-------------------------------UART--------------------------------------------------

    covergroup cg_serial_format;
        cp_wls : coverpoint cur_serial.wls {
                  bins b5={WLS_5}; 
                  bins b6={WLS_6}; 
                  bins b7={WLS_7}; 
                  bins b8={WLS_8}; }

        cp_par : coverpoint cur_serial.parity {
                  bins none={PAR_NONE}; 
                  bins odd={PAR_ODD}; 
                  bins even={PAR_EVEN};
                  bins mark={PAR_MARK}; 
                  bins space={PAR_SPACE}; }

        cp_stop: coverpoint cur_serial.stop  { 
                  bins one={STOP_1}; 
                  bins two={STOP_2}; }

        cp_dir : coverpoint cur_serial.dir   {
                  bins to_dut={DIR_SLAVE_TO_DUT}; 
                  bins from_dut={DIR_DUT_TO_SLAVE}; }

        cx_wls_par_dir : cross cp_wls, cp_par, cp_dir;
    endgroup

    covergroup cg_data_patterns;
        cp_data : coverpoint cur_serial.data {
            bins all_0  = {8'h00}; bins all_1  = {8'hFF};
            bins walk1[]= {8'h01,8'h02,8'h04,8'h08,8'h10,8'h20,8'h40,8'h80};
            bins walk0[]= {8'hFE,8'hFD,8'hFB,8'hF7,8'hEF,8'hDF,8'hBF,8'h7F};
            bins alt_AA = {8'hAA}; bins alt_55 = {8'h55};
            bins low    = {[8'h01:8'h3F]};
            bins mid    = {[8'h40:8'hBF]};
            bins high   = {[8'hC0:8'hFE]}; }
        cp_dir : coverpoint cur_serial.dir {
            bins rx={DIR_SLAVE_TO_DUT}; bins tx={DIR_DUT_TO_SLAVE}; }
        cx_data_dir : cross cp_data, cp_dir;
    endgroup

    covergroup cg_error_inject;
        cp_pe  : coverpoint cur_serial.inj_parity_err  { bins n={0}; bins y={1}; }
        cp_fe  : coverpoint cur_serial.inj_framing_err { bins n={0}; bins y={1}; }
        cp_brk : coverpoint cur_serial.inj_break       { bins n={0}; bins y={1}; }
        cx_err : cross cp_pe, cp_fe, cp_brk;
    endgroup
  
function new(string name="uart_cov", uvm_component parent);
        super.new(name, parent);
        cur_apb    = apb_tx::type_id::create("cov_apb");
        cur_serial = serial_seq_item::type_id::create("cov_serial");
        cg_apb_ops      = new(); 
        cg_lcr_config  = new();
        cg_fcr_config   = new(); 
        cg_lsr_flags    = new(); 
        cg_serial_format=new();
        cg_data_patterns= new(); 
        cg_error_inject = new();
    endfunction

function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        apb_imp = new("apb_imp",this);
        txd_imp = new("txd_imp",this);
        rxd_imp = new("rxd_imp",this);
    endfunction

  function void write_apb(apb_tx t);
        cur_apb = t;
        cg_apb_ops.sample();    
        cg_lcr_config.sample();
        cg_fcr_config.sample(); 
        cg_lsr_flags.sample();  

    endfunction

    function void write_txd(serial_seq_item t);
        cur_serial = t;
        cg_serial_format.sample(); 
        cg_data_patterns.sample();
        cg_error_inject.sample();
    endfunction

    function void write_rxd(serial_seq_item t);
        cur_serial = t;
        cg_serial_format.sample(); 
        cg_data_patterns.sample();
        cg_error_inject.sample();
    endfunction

 /* function void report_phase(uvm_phase phase);

  `uvm_info("COV_RPT",
    $sformatf(
      "\n------------------------------------------\n"
      "          UART1 COVERAGE REPORT           \n"
      "------------------------------------------\n"
      "CG1 APB Reg Operations : %6.2f%%\n"
      "CG2 LCR Config Space   : %6.2f%%\n"
      "CG3 FCR FIFO Config    : %6.2f%%\n"
      "CG5 LSR Status Flags   : %6.2f%%\n"
      "CG6 Serial Frame Format: %6.2f%%\n"
      "CG7 Data Patterns      : %6.2f%%\n"
      "CG8 Error Injection    : %6.2f%%\n"
      "------------------------------------------\n",
      cg_apb_ops.get_coverage(),
      cg_lcr_config.get_coverage(),
      cg_fcr_config.get_coverage(),
      cg_lsr_flags.get_coverage(),
      cg_serial_format.get_coverage(),
      cg_data_patterns.get_coverage(),
      cg_error_inject.get_coverage()
    ),
    UVM_NONE
  )

endfunction*/

function void report_phase(uvm_phase phase);
    string rpt;

    // Build the report string into a local variable first
    // Never embed multi-line $sformatf directly inside `uvm_info on Cadence
    rpt = $sformatf(
        "\n+---------------------------------------+\n");
    rpt = {rpt, $sformatf(
        "|        UART1 COVERAGE REPORT         |\n")};
    rpt = {rpt, $sformatf(
        "+---------------------------------------+\n")};
    rpt = {rpt, $sformatf(
        "| CG1 APB Reg Operations  : %6.2f%%    |\n",
        cg_apb_ops.get_coverage())};
    rpt = {rpt, $sformatf(
        "| CG2 LCR Config Space    : %6.2f%%    |\n",
        cg_lcr_config.get_coverage())};
    rpt = {rpt, $sformatf(
        "| CG3 FCR FIFO Config     : %6.2f%%    |\n",
        cg_fcr_config.get_coverage())};
    rpt = {rpt, $sformatf(
        "| CG5 LSR Status Flags    : %6.2f%%    |\n",
        cg_lsr_flags.get_coverage())};
    rpt = {rpt, $sformatf(
        "| CG6 Serial Frame Format : %6.2f%%    |\n",
        cg_serial_format.get_coverage())};
    rpt = {rpt, $sformatf(
        "| CG7 Data Patterns       : %6.2f%%    |\n",
        cg_data_patterns.get_coverage())};
    rpt = {rpt, $sformatf(
        "| CG8 Error Injection     : %6.2f%%    |\n",
        cg_error_inject.get_coverage())};
    rpt = {rpt, $sformatf(
        "+---------------------------------------+\n")};

    // Now pass the pre-built string — single clean argument to the macro
    `uvm_info("COV_RPT", rpt, UVM_NONE)

endfunction
endclass
