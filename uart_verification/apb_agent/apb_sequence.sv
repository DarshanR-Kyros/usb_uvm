class uart_base_seq extends uvm_sequence #(apb_tx);
    
    `uvm_object_utils(uart_base_seq)
     uart_slave_model slave;
  
    bit is_error_test;
    
    bit [ADDR_WIDTH-1:0] addr_queue [$];
    bit [ADDR_WIDTH-1:0] temp_addr;

    function new(string name= "uart_base_seq");
        super.new(name);
    endfunction
    
    virtual task body();

    if (!uvm_config_db#(bit)::get(null,get_full_name(),"is_error_test",is_error_test)) begin

      is_error_test = 0;

      `uvm_warning("CFG","is_error_test not found in uart_base_seq, defaulting to 0")
    end

    `uvm_info("UART_SEQ",$sformatf("is_error_test = %0d", is_error_test),UVM_MEDIUM)

  endtask

    // APB write helper  (pwrite=1)
    task apb_write(input bit [ADDR_WIDTH-1:0] paddr, input bit [WIDTH-1:0] pwdata);
        apb_tx item = apb_tx::type_id::create("wr_item");
        start_item(item);
        item.paddr  = paddr;
        item.pwdata = pwdata;
        item.pwrite = 1'b1;
        finish_item(item);
        if (item.pslverr)begin
  if (is_error_test) begin   
           `uvm_info("SEQ",$sformatf("PSLVERR on WRITE paddr=0x%02h pwdata=0x%02h",paddr, pwdata),UVM_LOW)
                     end
    else begin
            `uvm_error("SEQ",$sformatf("PSLVERR on WRITE paddr=0x%02h pwdata=0x%02h",paddr,pwdata))
         end
                       end
    endtask : apb_write

    // APB read helper  (pwrite=0)  ? returns prdata
    task apb_read(input  bit [ADDR_WIDTH-1:0] paddr,
                  output bit [OUT_WIDTH-1:0] prdata);
        apb_tx item = apb_tx::type_id::create("rd_item");
        start_item(item);
        item.paddr  = paddr;
        item.pwdata = 8'h00;
        item.pwrite = 1'b0;
        finish_item(item);
        prdata = item.prdata;
        if (item.pslverr)begin
  if (is_error_test) begin   
           `uvm_info("SEQ",$sformatf("PSLVERR on WRITE paddr=0x%02h pwdata=0x%02h",paddr, item.pwdata),UVM_LOW)
                     end
    else begin
            `uvm_error("SEQ",$sformatf("PSLVERR on WRITE paddr=0x%02h pwdata=0x%02h",paddr, item.pwdata))
         end
                       end
    endtask : apb_read
   
    // Poll LSR until specified bit is set (with iteration timeout)
    task poll_lsr(input int    bit_pos,
                  input int    timeout = 50_000,
                  input string label   = "");
        bit [REG_WIDTH:0] lsr_val;
        int       cnt = 0;
        do begin
   $display("[%0t] POLL START", $time);            
            apb_read(ADDR_LSR, lsr_val);
            $display("[%0t] POLL DONE lsr=0x%0h bit=%0b",
            $time, lsr_val, lsr_val[bit_pos]);
            $display("[%0t] poll_lsr: lsr_val=%0h bit_pos=%0d bit=%0b",
         $time, lsr_val, bit_pos, lsr_val[bit_pos]);
            `uvm_info("POLL_LSR",$sformatf("LSR read = 0x%0h, bit[%0d]=%0b", lsr_val, bit_pos, lsr_val[bit_pos]),UVM_LOW)
            if (++cnt > timeout)
                `uvm_fatal("SEQ_TIMEOUT",
                    $sformatf("poll_lsr: bit[%0d] (%s) never set after %0d polls",
                               bit_pos, label, timeout))
        end while (!lsr_val[bit_pos]);
        $display("[%0t] EXITING POLL", $time);
    endtask : poll_lsr

    // Write one byte to THR  (polls THRE first)
    task thr_write(input bit [WIDTH-1:0] data);
        poll_lsr(LSR_TFULL, 500_000, "TFULL");
        apb_write(ADDR_THR, data);
        `uvm_info("SEQ", $sformatf("THR write 0x%02h", data), UVM_HIGH)
    endtask : thr_write

    // Read one byte from RBR  (polls DR first)
    task rbr_read(output bit [OUT_WIDTH-1:0] data);
        poll_lsr(LSR_DR, 500_000, "DR");
        apb_read(ADDR_RBR, data);
        `uvm_info("SEQ", $sformatf("RBR read 0x%02h", data), UVM_HIGH)
    endtask : rbr_read

    // Wait until TEMT (transmitter fully empty)
    task wait_temt();
        poll_lsr(LSR_TEMT, 1000_000, "TEMT");
    endtask

endclass : uart_base_seq


// -------------Initialisation-----------------------
class uart_init_seq extends uart_base_seq;
    `uvm_object_utils(uart_init_seq)

    // Knobs set by the test
    int      baud_divisor = 27;    // 50 MHz / (16 × 115200) - 27
    int      clk_mhz      = 50;
    wls_e    wls           = WLS_8;
    parity_e parity        = PAR_NONE;
    stop_e   stop          = STOP_1;
    osm_e    osm           = OSM_16X;
    bit      fifo_en       = 1'b1;
    bit      brk           = 1'b0; 
    bit[1:0] fifo_trig     = 2'b11;  // 14-byte trigger

    function new(string name = "uart_init_seq");
        super.new(name);
    endfunction

    task body();
        bit [REG_WIDTH-1:0] lcr_val;

        `uvm_info("INIT",
            $sformatf("UART1 init: div=%0d clk=%0dMHz WLS=%s PAR=%s OSM=%s FIFO=%0b",
                baud_divisor, clk_mhz, wls.name(), parity.name(),
                osm.name(), fifo_en), UVM_MEDIUM)
        if(is_error_test) begin
        apb_write(ADDR_INVALID, 8'h40);                     // INVALID
        end

        // Step 1: DLAB=1 ? write baud divisor
        apb_write(ADDR_LCR, 8'h80);                     // DLAB=1
        apb_write(ADDR_DLL, baud_divisor[7:0]);          // divisor LSB
        apb_write(ADDR_DLH, baud_divisor[15:8]);         // divisor MSB

        // Step 2: DLAB=0 + line format
        lcr_val      = 8'h00;
        lcr_val[1:0] = wls;
        lcr_val[2]   = (stop   == STOP_2)   ? 1'b1 : 1'b0;
        lcr_val[3]   = (parity != PAR_NONE) ? 1'b1 : 1'b0;
        lcr_val[4]   = (parity == PAR_EVEN ||
                         parity == PAR_SPACE) ? 1'b1 : 1'b0;
        lcr_val[5]   = (parity == PAR_MARK ||
                         parity == PAR_SPACE) ? 1'b1 : 1'b0;
        lcr_val[6]   = brk;                 
        //apb_write(ADDR_LCR, 8'b01100000);                   // DLAB=0
        apb_write(ADDR_LCR, lcr_val);                   // DLAB=0
        // Step 3: FIFO config (FIFOEN must be written first)
        if (fifo_en) begin
         //   apb_write(ADDR_FCR, {2'b00, 2'b00, 1'b0, 1'b1, 1'b1, 1'b1});
               //                 trig[7:6] rsvd[5:4] DMA[3] TXCLR[2] RXCLR[1] FIFOEN[0]
            apb_write(ADDR_FCR, 8'h01);                 // FIFOEN only first
                                
        end else
            apb_write(ADDR_FCR, 8'h00);

        // Step 4: MDR
        if(osm ==OSM_16X)
        apb_write(ADDR_MDR, 8'h00);
        else
        apb_write(ADDR_MDR, 8'h01);

        // Step 5: Mirror config onto slave model
        if (slave != null) begin
            slave.set_baud(baud_divisor, clk_mhz, osm);
            slave.set_protocol(wls, parity, stop);
        end

        `uvm_info("INIT", "UART1 initialisation complete", UVM_MEDIUM)
    endtask : body

endclass : uart_init_seq

//---------------TX test---------------------
class uart_tx_seq extends uart_base_seq;
    `uvm_object_utils(uart_tx_seq)

    rand int       num_bytes;
    rand bit [7:0] payload[];

    constraint c_size  { num_bytes inside {[1:1000]}; }
    constraint c_array { payload.size() == num_bytes; }

    function new(string name = "uart_tx_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info("TX_SEQ",
            $sformatf("UART1-slave : %0d byte(s)", num_bytes), UVM_MEDIUM)
        foreach (payload[i]) begin
            thr_write(payload[i]);
            `uvm_info("TX_SEQ",
                $sformatf("[%0d/%0d] THR - 0x%02h", i+1, num_bytes, payload[i]),
                UVM_HIGH)
        end 
        wait_temt();
      //  apb_write(ADDR_LCR, 8'b01100000);                   // DLAB=0
    //    apb_write(ADDR_LCR, 8'b00000000);                   // DLAB=0

        `uvm_info("TX_SEQ", "All bytes transmitted (TEMT=1)", UVM_MEDIUM)
    endtask : body

endclass : uart_tx_seq

// --------------RX TEST----------------------
class uart_rx_seq extends uart_base_seq;
    `uvm_object_utils(uart_rx_seq)

    rand int       num_bytes;
    rand bit [7:0] payload[];

    constraint c_size  { num_bytes inside {[1:1000]}; }
    constraint c_array { payload.size() == num_bytes; }

    function new(string name = "uart_rx_seq");
        super.new(name);
    endfunction

    task body();
        bit [OUT_WIDTH-1:0] rd;
        if (slave == null) `uvm_fatal("RX_SEQ","slave handle is null")
        `uvm_info("RX_SEQ",
            $sformatf("slave?UART1 : %0d byte(s) on RXD", num_bytes), UVM_MEDIUM)
        foreach (payload[i]) slave.send_byte(payload[i]);
        foreach (payload[i]) begin
            rbr_read(rd);
            `uvm_info("RX_SEQ",
                $sformatf("[%0d/%0d] RBR ? 0x%02h", i+1, num_bytes, rd), UVM_HIGH)
        end
    endtask : body

endclass : uart_rx_seq

//----------random test--------------

class uart_random_seq extends uart_base_seq;

  `uvm_object_utils(uart_random_seq)

  rand int unsigned num_transfers;

  rand bit [7:0] tx_data[];

  rand wls_e     wls_cfg;
  rand bit       stop_bit_cfg;
  rand bit       parity_en;
  rand bit       even_parity;
  rand bit       stick_parity;
  rand bit [1:0] fifo_trigger;
  rand bit       fifo_en;
  rand int       baud_divisor;
  int clk_mhz = 50;
  rand bit       osm;

constraint c_div {
  baud_divisor inside {
    16'd27,   // 115200
    16'd54,   // 57600
    16'd81,   // 38400
    16'd163,  // 19200
    16'd326,  // 9600
    16'd651,  // 4800
    16'd1302  // 2400
  };
}
  constraint c_num {
    num_transfers inside {[1:500]};
  }

  constraint c_array {
    tx_data.size() == num_transfers;
  }

  function new(string name="uart_random_seq");
    super.new(name);
  endfunction

  function bit [7:0] mask_by_wls(bit [7:0] data, wls_e wls);
  case (wls)
    WLS_5  : mask_by_wls = data & 8'h1F; // bits [4:0]
    WLS_6  : mask_by_wls = data & 8'h3F; // bits [5:0]
    WLS_7  : mask_by_wls = data & 8'h7F; // bits [6:0]
    WLS_8  : mask_by_wls = data & 8'hFF; // bits [7:0]
    default: mask_by_wls = data;
  endcase
endfunction

task run_init_seq;
    bit [7:0] lcr;
    bit [OUT_WIDTH-1:0] data;
    parity_e parity_cfg;
    
    apb_write(ADDR_LCR, 8'h80);                     // DLAB=1
        apb_read(ADDR_LCR, data);    
    apb_write(ADDR_DLL, baud_divisor[7:0]);          // divisor LSB
        apb_read(ADDR_DLL, data);    
    apb_write(ADDR_DLH, baud_divisor[15:8]);         // divisor MSB
        apb_read(ADDR_DLH, data);    

    //------------------------------------------------------------------
    // Randomized LCR configuration
    //------------------------------------------------------------------

    lcr[1:0] = wls_cfg;
    lcr[2]   = stop_bit_cfg;
    lcr[3]   = parity_en;
    lcr[4]   = even_parity;
    lcr[5]   = stick_parity;

    apb_write(ADDR_LCR, lcr);

    //------------------------------------------------------------------
    // FIFO enable
    //------------------------------------------------------------------

    apb_write(ADDR_FCR,
      {2'b11, 2'b11, 1'b1, 1'b1, 1'b1, fifo_en});
        apb_read(ADDR_FCR, data);    
    apb_write(ADDR_FCR,
      {2'b00, 2'b00, 1'b0, 1'b0, 1'b0, fifo_en});
        apb_read(ADDR_FCR, data);    

    // Step 4: MDR
        if(osm == OSM_16X) begin
        apb_write(ADDR_MDR, 8'h00);
        apb_read(ADDR_MDR, data);       end 
        else begin
        apb_write(ADDR_MDR, 8'h01);
        apb_read(ADDR_MDR, data);    end    


    if (!parity_en)
        parity_cfg = PAR_NONE;
    else if (stick_parity && !even_parity)
        parity_cfg = PAR_MARK;
    else if (stick_parity && even_parity)
        parity_cfg = PAR_SPACE;
    else if (even_parity)
        parity_cfg = PAR_EVEN;
    else
        parity_cfg = PAR_ODD;
    
    // Step 5: Mirror config onto slave model
        if (slave != null) begin
        slave.set_baud(baud_divisor, clk_mhz, osm);
        slave.set_protocol(wls_cfg, parity_cfg, stop_bit_cfg);
        end
  endtask


  task body();

    bit [7:0] rd;
    bit [7:0] exp_data;

    `uvm_info("RAND_SEQ",
      $sformatf("Starting randomized UART sequence : transfers=%0d",
                num_transfers),
      UVM_MEDIUM)
    
    run_init_seq;

  //  #(2 * slave.bit_period_ns);

    // Random TX traffic
    foreach (tx_data[i]) begin

      poll_lsr(LSR_TFULL, 10000000, "TFULL");

      thr_write(tx_data[i]);

      `uvm_info("RAND_SEQ",
        $sformatf("TX[%0d] = 0x%02h",
                  i, tx_data[i]),
        UVM_HIGH)
    end
    wait_temt();
        `uvm_info("TX_SEQ", "All bytes transmitted (TEMT=1)", UVM_MEDIUM)
    

    // Random RX traffic
    if (slave != null) begin

      foreach (tx_data[i]) begin
        slave.send_byte(tx_data[i]);
        end
      foreach (tx_data[i]) begin    
      exp_data = mask_by_wls(tx_data[i], wls_cfg);
       $display(" verifying exp_data=%d tx_data=%d wls=%d",exp_data,tx_data[i],wls_cfg);
        rbr_read(rd);
        if (rd !== exp_data) begin
          `uvm_error("RAND_SEQ",
            $sformatf("RX MISMATCH idx=%0d exp_data=0x%02h got=0x%02h",
                      i, tx_data[i], rd))
        end
        else begin
          `uvm_info("RAND_SEQ",
            $sformatf("RX MATCH idx=%0d data=0x%02h",
                      i, rd),
            UVM_HIGH)
        end
      end
    end

    `uvm_info("RAND_SEQ",
      "Random UART sequence completed",
      UVM_MEDIUM)

  endtask

endclass


//--------------Bidir test -----------------------------
class uart_bidir_seq extends uart_base_seq;
    `uvm_object_utils(uart_bidir_seq)

    rand int       num_bytes;
    rand bit [7:0] tx_payload[];
    rand bit [7:0] rx_payload[];

    constraint c_size   { num_bytes inside {[4:100]}; }
    constraint c_tx_sz  { tx_payload.size() == num_bytes; }
    constraint c_rx_sz  { rx_payload.size() == num_bytes; }

    function new(string name = "uart_bidir_seq");
        super.new(name);
    endfunction

    task body();
        if (slave == null) `uvm_fatal("BIDIR_SEQ","slave handle is null")
        `uvm_info("BIDIR_SEQ",
            $sformatf("Bidirectional: %0d bytes each direction", num_bytes),
            UVM_MEDIUM)
        // Pre-load slave TX queue
        foreach (rx_payload[i]) slave.send_byte(rx_payload[i]);
        $display("Num bytes = %0d",num_bytes);
        fork
            begin   // TX: UART1 - slave
                foreach (tx_payload[i]) 
                begin
                thr_write(tx_payload[i]);
                end
                wait_temt();
        `uvm_info("TX_SEQ", "All bytes transmitted (TEMT=1)", UVM_MEDIUM)
                
            end
            begin   // RX: slave - UART1
                foreach (rx_payload[i]) begin
                    bit [7:0] rd; rbr_read(rd);
                end
            end
        join
        `uvm_info("BIDIR_SEQ", "Bidirectional transfer complete", UVM_MEDIUM)
    endtask : body

endclass : uart_bidir_seq

//----------Error seq---------------------
class uart_error_seq extends uart_base_seq;
    `uvm_object_utils(uart_error_seq)

    typedef enum { ERR_PARITY, ERR_FRAMING, ERR_BREAK, ERR_OVERRUN } err_e;
    rand err_e err_type;

    function new(string name = "uart_error_seq");
        super.new(name);
    endfunction

    task body();
        bit [7:0] lsr_val, dummy;
        if (slave == null) `uvm_fatal("ERR_SEQ","slave handle is null")


case (err_type)
            ERR_PARITY : begin
                `uvm_info("ERR_SEQ","Injecting parity error",UVM_MEDIUM)
                apb_write(ADDR_LCR, 8'h1B); // WLS=8 PEN=1 EPS=1
                slave.set_protocol(WLS_8, PAR_EVEN, STOP_1);
                slave.send_byte(8'hB5, .pe(1));
                poll_lsr(LSR_DR, 100_000, "DR");                                
                poll_lsr(LSR_PE, 200_000, "PE");
                 apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_PE])
                    `uvm_error("ERR_SEQ","PE bit not set in LSR!")
                else
                    `uvm_info("ERR_SEQ","PASS: PE set",UVM_MEDIUM)
                apb_read(ADDR_RBR, dummy);
                slave.send_byte(8'hA5, .pe(1));
                poll_lsr(LSR_DR, 100_000, "DR");                                
                poll_lsr(LSR_PE, 200_000, "PE");
                 apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_PE])
                    `uvm_error("ERR_SEQ","PE bit not set in LSR!")
                else
                    `uvm_info("ERR_SEQ","PASS: PE set",UVM_MEDIUM)
                apb_read(ADDR_RBR, dummy);  
                 slave.send_byte(8'hC5, .pe(1));
                poll_lsr(LSR_DR, 100_000, "DR");                                
                poll_lsr(LSR_PE, 200_000, "PE");
                 apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_PE])
                    `uvm_error("ERR_SEQ","PE bit not set in LSR!")
                else
                    `uvm_info("ERR_SEQ","PASS: PE set",UVM_MEDIUM)
                apb_read(ADDR_RBR, dummy); 
                //apb_write(ADDR_LCR, 8'h03);
                //slave.set_protocol(WLS_8, PAR_NONE, STOP_1);
            end

            ERR_FRAMING : begin
                `uvm_info("ERR_SEQ","Injecting framing error",UVM_MEDIUM)
                slave.send_byte(8'h44, .fe(1));
                poll_lsr(LSR_DR, 100_000, "DR");                                                
                poll_lsr(LSR_FE, 200_000, "FE");
                apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_FE])
                    `uvm_error("ERR_SEQ","FE bit not set in LSR!")
                else
                    `uvm_info("ERR_SEQ","PASS: FE set",UVM_MEDIUM)
                apb_read(ADDR_RBR, dummy);
                slave.send_byte(8'h33, .fe(1));
                poll_lsr(LSR_DR, 100_000, "DR");                                                
                poll_lsr(LSR_FE, 200_000, "FE");
                apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_FE])
                    `uvm_error("ERR_SEQ","FE bit not set in LSR!")
                else
                    `uvm_info("ERR_SEQ","PASS: FE set",UVM_MEDIUM)
                apb_read(ADDR_RBR, dummy);
            end

            ERR_BREAK : begin
                `uvm_info("ERR_SEQ","Injecting BREAK condition",UVM_MEDIUM)
                slave.send_byte(8'h00, .brk(1));
                slave.send_byte(8'h01);
                poll_lsr(LSR_DR, 100_000, "DR");                                                
                poll_lsr(LSR_BI, 500_000, "BI");
                apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_BI])
                    `uvm_error("ERR_SEQ","BI bit not set in LSR!")
                else
                    `uvm_info("ERR_SEQ","PASS: BI set",UVM_MEDIUM)
                apb_read(ADDR_RBR, dummy);
               poll_lsr(LSR_DR, 100_000, "DR");   
                apb_read(ADDR_RBR, dummy);                
                
            end

            ERR_OVERRUN : begin
                `uvm_info("ERR_SEQ","Injecting overrun (non-FIFO)",UVM_MEDIUM)
                apb_write(ADDR_FCR, 8'h01);   // disable FIFO
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h22);
                slave.send_byte(8'h33);
                slave.send_byte(8'h33);
                #(2 * 10 * 1000ns);
                poll_lsr(LSR_DR, 100_000, "DR");                                                
                poll_lsr(LSR_OE, 100_00000, "OE");
                apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_OE])
                    `uvm_error("ERR_SEQ","OE bit not set in LSR!")
                else
                    `uvm_info("ERR_SEQ","PASS: OE set",UVM_MEDIUM)
                apb_read(ADDR_RBR, dummy);
                apb_write(ADDR_FCR, 8'hff);   // re-enable FIFO
                #(2 * 10 * 1000ns);                
                apb_write(ADDR_FCR, 8'h00);   // re-enable FIFO
            end
        endcase
       /* case (err_type)
            ERR_PARITY : begin
                `uvm_info("ERR_SEQ","Injecting parity error",UVM_MEDIUM)
                apb_write(ADDR_LCR, 8'h1B); // WLS=8 PEN=1 EPS=1
                slave.set_protocol(WLS_8, PAR_EVEN, STOP_1);
                slave.send_byte(8'hB5, .pe(1));
                poll_lsr(LSR_PE, 200_000, "PE");
                apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_PE])
                    `uvm_error("ERR_SEQ","PE bit not set in LSR!")
                else
                    `uvm_info("ERR_SEQ","PASS: PE set",UVM_MEDIUM)
                apb_write(ADDR_LCR, 8'h03);
                slave.set_protocol(WLS_8, PAR_NONE, STOP_1);
                apb_read(ADDR_RBR, dummy);
            end

            ERR_FRAMING : begin
                `uvm_info("ERR_SEQ","Injecting framing error",UVM_MEDIUM)
                apb_write(ADDR_LCR, 8'h1B); // WLS=8 PEN=1 EPS=1   
                slave.set_protocol(WLS_8, PAR_EVEN, STOP_1);                
                slave.send_byte(8'hA5, .fe(1));
                poll_lsr(LSR_FE, 200_000, "FE");
                apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_FE])
                    `uvm_error("ERR_SEQ","FE bit not set in LSR!")
                else
                    `uvm_info("ERR_SEQ","PASS: FE set",UVM_MEDIUM)
                apb_read(ADDR_RBR, dummy);
            end

            ERR_BREAK : begin
                `uvm_info("ERR_SEQ","Injecting BREAK condition",UVM_MEDIUM)
                 apb_write(ADDR_LCR, 8'h1B); // WLS=8 PEN=1 EPS=1
                slave.set_protocol(WLS_8, PAR_EVEN, STOP_1);
                slave.send_byte(8'h00,.fe(0), .brk(1));
                poll_lsr(LSR_BI, 500_000, "BI");
                apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_BI])
                    `uvm_error("ERR_SEQ","BI bit not set in LSR!")
                else
                    `uvm_info("ERR_SEQ","PASS: BI set",UVM_MEDIUM)
                apb_read(ADDR_RBR, dummy);
            end

            ERR_OVERRUN : begin
                `uvm_info("ERR_SEQ","Injecting overrun (non-FIFO)",UVM_MEDIUM)
                apb_write(ADDR_LCR, 8'h1B); // WLS=8 PEN=1 EPS=1
                slave.set_protocol(WLS_8, PAR_EVEN, STOP_1);                
                apb_write(ADDR_FCR, 8'h00);   // disable FIFO
                slave.send_byte(8'h11);
                slave.send_byte(8'h22);
                #(2 * 10 * 1000ns);
                poll_lsr(LSR_OE, 100_000, "OE");
                apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_OE])
                    `uvm_error("ERR_SEQ","OE bit not set in LSR!")
                else
                    `uvm_info("ERR_SEQ","PASS: OE set",UVM_MEDIUM)
                apb_read(ADDR_RBR, dummy);
                apb_write(ADDR_FCR, 8'hC9);   // re-enable FIFO
            end
        endcase*/
    endtask : body

endclass : uart_error_seq

//---------------------- fifo seq---------------
class uart_fifo_seq extends uart_base_seq;
    `uvm_object_utils(uart_fifo_seq)

    typedef enum { FILL_TX, RX_FIFO_FULL, RX_OVERFLOW } fifo_mode_e;
    rand fifo_mode_e mode;

    function new(string name = "uart_fifo_seq");
        super.new(name);
    endfunction

  
    task body();
     // Enable FIFO, clear RX and TX FIFO
     apb_write(ADDR_FCR, 8'h07);
     apb_write(ADDR_FCR, 8'h01);

           case (mode)
            FILL_TX : begin
                `uvm_info("FIFO_SEQ","FILL_TX: burst 16 bytes to TX FIFO",UVM_MEDIUM)
                for (int i = 0; i < DEPTH; i++)
                    apb_write(ADDR_THR, 8'(i));
                wait_temt();
            end

            RX_FIFO_FULL : begin
            bit [7:0] rd;

        	`uvm_info("FIFO_SEQ", "RX_FIFO_FILL: sending and reading RX FIFO data", UVM_MEDIUM)

        	if (slave == null)
          	`uvm_fatal("FIFO_SEQ", "slave handle is null")

        	for (int i = 0; i < DEPTH; i++) begin
          	slave.send_byte($urandom_range(0, 255));
                poll_lsr(LSR_DR, 200_000, "RX DR");
          	apb_read(ADDR_RBR,rd);
        	end
                      end

            RX_OVERFLOW : begin
                bit [7:0] lsr_val;
                if (slave != null)
                    repeat(DEPTH+1) slave.send_byte($urandom_range(0,255));
          	poll_lsr(LSR_OE, 200_000, "RX OE");
                apb_read(ADDR_LSR, lsr_val);
                if (!lsr_val[LSR_OE])
                    `uvm_error("FIFO_SEQ","OE not set after RX FIFO overflow!")
                else
                    `uvm_info("FIFO_SEQ","PASS: OE set after overflow",UVM_MEDIUM)
                repeat(DEPTH) begin bit [7:0] d; rbr_read(d); end
            end
        endcase
    endtask : body

endclass : uart_fifo_seq

//-----------Loopback seq------------------

class uart_loopback_seq extends uart_base_seq;
  `uvm_object_utils(uart_loopback_seq)

  rand int       num_bytes;
  rand bit [7:0] payload[];

  constraint c_size  { num_bytes inside {[4:16]}; }
  constraint c_array { payload.size() == num_bytes; }

  function new(string name = "uart_loopback_seq");
    super.new(name);
  endfunction

  task body();
    bit [7:0] rd;

    if (slave == null)
      `uvm_fatal("LB_SEQ", "slave handle is null")

    `uvm_info("LB_SEQ",
      $sformatf("External loopback using slave model: %0d bytes", num_bytes),
      UVM_MEDIUM)

    foreach (payload[i]) begin
      poll_lsr(LSR_TFULL, 10000000, "TFULL");

      // DUT TX path: write data to THR
      thr_write(payload[i]);

      // Wait until DUT TX completes
      wait_temt();

      // Slave echoes same byte back to DUT RXD
      slave.send_byte(payload[i]);

      // Wait for DUT RX data ready and read RBR
      rbr_read(rd);

      if (rd !== payload[i])
        `uvm_error("LB_SEQ",
          $sformatf("[%0d] FAIL sent=0x%02h got=0x%02h",
                    i, payload[i], rd))
      else
        `uvm_info("LB_SEQ",
          $sformatf("[%0d] OK 0x%02h", i, rd),
          UVM_HIGH)
    end

    `uvm_info("LB_SEQ", "External loopback complete", UVM_MEDIUM)
  endtask

endclass : uart_loopback_seq
