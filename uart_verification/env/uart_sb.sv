import uart_pkg::*;  

class uart_sb extends uvm_scoreboard;
    `uvm_component_utils(uart_sb)
 
    // Analysis FIFOs
    uvm_tlm_analysis_fifo #(apb_tx)    apb_fifo;
    uvm_tlm_analysis_fifo #(serial_seq_item) txd_fifo;
    uvm_tlm_analysis_fifo #(serial_seq_item) rxd_fifo;
 
    bit [7:0] exp_txd_q[$];
    bit [7:0] exp_rbr_q[$];
    bit is_error_test;
 
    // Shadow registers (track what the test writes into UART1)
    bit       dlab         = 1'b0;
    bit       fifo_enabled = 1'b0;
    wls_e     sh_wls       = WLS_8;   // ? used for masking
    parity_e  sh_parity    = PAR_NONE;
    stop_e    sh_stop      = STOP_1;
 
    // Statistics
    int tx_ok  = 0, tx_err = 0;
    int rx_ok  = 0, rx_err = 0;
 
    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction
 
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        apb_fifo = new("apb_fifo", this);
        txd_fifo = new("txd_fifo", this);
        rxd_fifo = new("rxd_fifo", this);
        if (!uvm_config_db#(bit)::get(this,"","is_error_test",is_error_test)) begin
        is_error_test = 0;
       `uvm_warning("CFG","is_error_test not found, defaulting to 0")
     end
    endfunction
 
    task run_phase(uvm_phase phase);
        fork
            process_apb();
            process_txd();
            process_rxd();
        join
    endtask
 
    // WLS MASK HELPER
    function automatic bit [7:0] wls_mask(wls_e w);
        case (w)
            WLS_5:   return 8'h1F;  // 0001_1111
            WLS_6:   return 8'h3F;  // 0011_1111
            WLS_7:   return 8'h7F;  // 0111_1111
            WLS_8:   return 8'hFF;  // 1111_1111
            default: return 8'hFF;
        endcase
    endfunction : wls_mask
 
    // APB TRANSACTION PROCESSING
    task process_apb();
        apb_tx item;
        forever begin
            apb_fifo.get(item);
            if (item.pwrite) check_write(item);
            else             check_read (item);
        end
    endtask
 
    //-------------------------------------------------------------------------
    task check_write(apb_tx item);
        if (item.pslverr)
            begin

  if (is_error_test) begin

    `uvm_info("SB",$sformatf("Unexpected PSLVERR on WRITE paddr=0x%02h pwdata=0x%02h",item.paddr, item.pwdata),UVM_LOW)

    end
    else begin

    `uvm_error("SB",$sformatf("Unexpected PSLVERR on WRITE paddr=0x%02h pwdata=0x%02h",item.paddr, item.pwdata))
         end

    end

    
        case (item.paddr)
 
            ADDR_THR : begin
             //   if (!dlab) begin
                bit [7:0] masked = item.pwdata & wls_mask(sh_wls);
 
                    exp_txd_q.push_back(masked);
 
                    `uvm_info("SB",
                        $sformatf("THR WR raw=0x%02h  mask=%s(0x%02h)  queued=0x%02h  [exp_txd_q depth=%0d]",
                                   item.pwdata, sh_wls.name(),wls_mask(sh_wls), masked,exp_txd_q.size()),UVM_HIGH)
                      end

            ADDR_DLL: begin
            `uvm_info("SB",$sformatf("DLL WR 0x%02h",item.pwdata),UVM_MEDIUM)
            end

            ADDR_DLH: begin
            `uvm_info("SB",$sformatf("DLH WR 0x%02h",item.pwdata),UVM_MEDIUM)
            end
 
             
            ADDR_FCR : begin
                fifo_enabled = item.pwdata[0];
                if (!item.pwdata[0]|| item.pwdata[1]) begin
                 //   exp_txd_q.delete();
                    exp_rbr_q.delete();
                end
                `uvm_info("SB",$sformatf("FCR WR 0x%02h FIFOEN=%0b TRIG=%0b",
                               item.pwdata, item.pwdata[0], item.pwdata[7:6]),UVM_MEDIUM)
            end
 
            ADDR_LCR : begin
                dlab = item.pwdata[7];
 
                if (!item.pwdata[7]) begin
                    // Only update WLS when DLAB=0 (real line-format write)
                    case (item.pwdata[1:0])
                        2'b00 : sh_wls = WLS_5;
                        2'b01 : sh_wls = WLS_6;
                        2'b10 : sh_wls = WLS_7;
                        2'b11 : sh_wls = WLS_8;
                    endcase
 
                    if (!item.pwdata[3])
                        sh_parity = PAR_NONE;
                    else
                        case ({item.pwdata[5], item.pwdata[4]})
                            2'b00 : sh_parity = PAR_ODD;
                            2'b01 : sh_parity = PAR_EVEN;
                            2'b10 : sh_parity = PAR_MARK;
                            2'b11 : sh_parity = PAR_SPACE;
                        endcase

                     if (!item.pwdata[2])
                        sh_stop = STOP_1;
                    else
                        sh_stop = STOP_2;
                        

                end
 
                `uvm_info("SB",
                    $sformatf("LCR WR 0x%02h  WLS=%s  PAR=%s  DLAB=%0b  mask=0x%02h",
                               item.pwdata, sh_wls.name(), sh_parity.name(),dlab, wls_mask(sh_wls)),
                    UVM_MEDIUM)
            end
 
            default :
                `uvm_info("SB",$sformatf("WR paddr=0x%02h pwdata=0x%02h",
                               item.paddr, item.pwdata), UVM_HIGH)
        endcase
    endtask : check_write
 
    //-------------------------------------------------------------------------
    task check_read(apb_tx item);
        if (item.pslverr)
             begin

  if (is_error_test) begin

    `uvm_info("SB",$sformatf("Unexpected PSLVERR on WRITE paddr=0x%02h pwdata=0x%02h",item.paddr, item.pwdata),UVM_LOW)

    end
    else begin

    `uvm_error("SB",$sformatf("Unexpected PSLVERR on WRITE paddr=0x%02h pwdata=0x%02h",item.paddr, item.pwdata))
         end

    end

 
        case (item.paddr)
 
            ADDR_RBR : begin
                if (!dlab) begin
                     
                    if (exp_rbr_q.size() > 0) begin
                        bit [7:0] exp   = exp_rbr_q.pop_front();
                        bit [7:0] got   = item.prdata & wls_mask(sh_wls);
                        bit [7:0] exp_m = exp & wls_mask(sh_wls);
            $display("Comparing rx data into tlm fifo exp=%0h dut=%0h",exp_m,got);            
 
                        if (got !== exp_m) begin
                            `uvm_error("SB",
                                $sformatf("RBR MISMATCH  got=0x%02h(raw=0x%02h)  exp=0x%02h  wls=%s par=%s stop=%s mask=0x%02h",
                                           got, item.prdata, exp_m,
                                           sh_wls.name(),sh_parity.name(),sh_stop.name(), wls_mask(sh_wls)))
                            rx_err++;
                        end else begin
                            `uvm_info("SB",$sformatf("RBR MATCH 0x%02h [%s]", got, sh_wls.name()), UVM_HIGH)
                            rx_ok++;
                        end
                    end else begin
                        `uvm_warning("SB",$sformatf("Unexpected RBR RD 0x%02h  no expected byte queued",item.prdata))
                      // `uvm_info("SB",$sformatf("Received unexpected RBR data: 0x%02h. No expected byte is present in the scoreboard queue.",item.prdata),UVM_LOW)
                    end
                end
            end
 
            // -- LSR read -----------------------------------------------------
            ADDR_LSR : begin
                `uvm_info("SB",
                    $sformatf(
                        "LSR=0x%02h [DR=%0b OE=%0b PE=%0b FE=%0b BI=%0b THRE=%0b TEMT=%0b]",
                        item.prdata,
                        item.prdata[LSR_DR],   item.prdata[LSR_OE],
                        item.prdata[LSR_PE],   item.prdata[LSR_FE],
                        item.prdata[LSR_BI],   item.prdata[LSR_THRE],
                        item.prdata[LSR_TEMT]),
                    UVM_MEDIUM)
            end
 
            default :
                `uvm_info("SB",
                    $sformatf("RD paddr=0x%02h prdata=0x%02h",
                               item.paddr, item.prdata), UVM_HIGH)
        endcase
    endtask : check_read
 
    // TXD FRAME PROCESSING
    task process_txd();
        serial_seq_item frame;
        forever begin
            txd_fifo.get(frame);
 
            if (exp_txd_q.size() > 0) begin
                bit [7:0] exp = exp_txd_q.pop_front();
 
                bit [7:0] got   = frame.data & wls_mask(frame.wls);
                bit [7:0] exp_m = exp        & wls_mask(frame.wls);
 
                if (got !== exp_m) begin
                    `uvm_error("SB",
                        $sformatf("TXD MISMATCH  got=0x%02h  exp=0x%02h  wls=%s  mask=0x%02h",
                                   got, exp_m, frame.wls.name(), wls_mask(frame.wls)))
                    tx_err++;
                end else begin
                    `uvm_info("SB",
                        $sformatf("TXD MATCH 0x%02h [%s]",
                                   got, frame.wls.name()), UVM_HIGH)
                    tx_ok++;
                end
 
            end else begin
                `uvm_warning("SB",$sformatf("Unexpected TXD frame 0x%02h  no THR write pending",frame.data))
            end
        end
    endtask : process_txd
 
    // RXD FRAME PROCESSING
    task process_rxd();
        serial_seq_item frame;
        forever begin
            rxd_fifo.get(frame);
            $display("getting rx data from tlm fifo %0h",frame.data);            
 
            if (!frame.inj_parity_err  &&
                !frame.inj_framing_err &&
                !frame.inj_break) begin
 

                bit [7:0] masked = frame.data & wls_mask(frame.wls);
                $display("Pushing rxd data into queue %0h",masked);
                exp_rbr_q.push_back(masked);
 
                `uvm_info("SB",
                    $sformatf("RXD frame raw=0x%02h  wls=%s  mask=0x%02h  queued=0x%02h  [exp_rbr_q depth=%0d]",
                               frame.data, frame.wls.name(),
                               wls_mask(frame.wls), masked,
                               exp_rbr_q.size()),
                    UVM_HIGH)
            end else begin
             bit [7:0] masked = frame.data & wls_mask(frame.wls);
                $display("Pushing rxd data with errors into queue %0h",masked);
                exp_rbr_q.push_back(masked);
                `uvm_info("SB",
                    $sformatf("RXD error-frame 0x%02h  queued (error injected)",
                               frame.data), UVM_MEDIUM)
            end
        end
    endtask : process_rxd
 
    //-----------------------------------------------------------------------
    function void report_phase(uvm_phase phase);
        string res = (tx_err+rx_err==0) ? "PASSED" : "FAILED";
        `uvm_info("SB_REPORT", $sformatf({
            "\n========== UART1 SCOREBOARD ==========\n"
           ,"  TX match=%0d  mismatch=%0d\n"
           ,"  RX match=%0d  mismatch=%0d\n"
           ,"  Result : %s\n"
           ,"======================================"
       },
            tx_ok, tx_err, rx_ok, rx_err, res), UVM_NONE)
        if (tx_err+rx_err > 0)
            `uvm_error("SB_REPORT", "SCOREBOARD: Test FAILED")
    endfunction
 
endclass : uart_sb
