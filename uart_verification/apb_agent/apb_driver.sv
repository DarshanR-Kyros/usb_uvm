class apb_driver extends uvm_driver #(apb_tx);
    
    `uvm_component_utils(apb_driver)

    virtual apb_intf vif;

    function new(string name,uvm_component parent);
        super.new(name,parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
       if(! uvm_config_db#(virtual apb_intf)::get(this,"","vif1",vif)) 
           `uvm_info(get_type_name(),$sformatf("failed get using resource db"),UVM_NONE)
       else
           `uvm_info(get_type_name(),$sformatf("successfully get using resource db"),UVM_NONE)
    endfunction

    task run_phase(uvm_phase phase);  
    apb_tx item;
        // Safe IDLE state
        vif.drv_cb.psel    <= 0;
        vif.drv_cb.penable <= 0;
        vif.drv_cb.pwrite  <= 0;
        vif.drv_cb.paddr   <= 0;
        vif.drv_cb.pwdata  <= 0;
        // Wait for reset release
      //  @(posedge vif.clk iff vif.rst === 1'b1);
     //   repeat(2) @(vif.drv_cb);
        forever begin
        `uvm_info("DRV", "Waiting for item", UVM_LOW)
            seq_item_port.get_next_item(item);
        `uvm_info("DRV", "Got item", UVM_LOW)
            if (item.pwrite) do_write(item);
            else             do_read (item);
            seq_item_port.item_done();
            
        end

    endtask

    task do_write(apb_tx item);
        // SETUP phase
        @(vif.drv_cb);
        vif.drv_cb.paddr   <= item.paddr;
        vif.drv_cb.pwdata  <= item.pwdata;
        vif.drv_cb.pwrite  <= 1'b1;
        vif.drv_cb.psel    <= 1'b1;
        vif.drv_cb.penable <= 1'b0;
        // ACCESS phase
        @(vif.drv_cb);
        vif.drv_cb.penable <= 1'b1;
    $display("wait of apb driver");
        
        // Wait pready
       // do @(vif.drv_cb); while (vif.drv_cb.pready !== 1'b1);
       wait (vif.drv_cb.pready == 1'b1);
        item.pslverr = vif.drv_cb.pslverr;
        if (item.pslverr)
           // `uvm_error("APB_DRV",$sformatf("PSLVERR on WRITE paddr=0x%02h pwdata=0x%02h",
                      //  item.paddr,item.pwdata))
           if (item.pslverr)
            `uvm_info("APB_DRV",
            $sformatf("PSLVERR on WRITE paddr=0x%02h pwdata=0x%02h",
                      item.paddr, item.pwdata),
            UVM_LOW)
        // IDLE
        @(vif.drv_cb);
        vif.drv_cb.psel    <= 0;
        vif.drv_cb.penable <= 0;
        vif.drv_cb.pwrite  <= 0;
        `uvm_info("APB_DRV", item.convert2string(), UVM_HIGH)
    endtask
 
    task do_read(apb_tx item);
        // SETUP phase
        @(vif.drv_cb);
        vif.drv_cb.paddr   <= item.paddr;
        vif.drv_cb.pwdata  <= 8'h00;
        vif.drv_cb.pwrite  <= 1'b0;
        vif.drv_cb.psel    <= 1'b1;
        vif.drv_cb.penable <= 1'b0;
        // ACCESS phase
        @(vif.drv_cb);
        vif.drv_cb.penable <= 1'b1;
       // Wait pready
      // wait (vif.drv_cb.pready == 1'b1);
     //  @(vif.drv_cb);

      //  do @(vif.drv_cb);
        while (vif.drv_cb.pready !== 1'b1)  begin @(vif.drv_cb); end
        item.prdata    = vif.drv_cb.prdata;
        item.pslverr   = vif.drv_cb.pslverr;
        `uvm_info("APB_DRV",$sformatf("READ paddr=0x%02h prdata=0x%02h",item.paddr, item.prdata), UVM_MEDIUM)

        if (item.pslverr)
            `uvm_error("APB_DRV",$sformatf("PSLVERR on READ paddr=0x%02h",item.paddr))
         // IDLE
      //  @(vif.drv_cb);
        vif.drv_cb.psel    <= 0;
        vif.drv_cb.penable <= 0;
        vif.drv_cb.pwrite  <= 1'b1;
        `uvm_info("APB_DRV", item.convert2string(), UVM_HIGH)
    endtask
   endclass
