class apb_monitor extends uvm_monitor;
    
    uvm_analysis_port #(apb_tx) ap_port;
    
    virtual apb_intf vif;

    apb_tx tx_1;

    `uvm_component_utils(apb_monitor)
    
    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap_port = new("ap_port",this);
    endfunction
    
     function void build_phase(uvm_phase phase);
        super.build_phase(phase);
       if(! uvm_config_db#(virtual apb_intf)::get(this,"","vif1",vif)) 
           `uvm_info(get_type_name(),$sformatf("failed get using resource db"),UVM_NONE)
       else
           `uvm_info(get_type_name(),$sformatf("successfully get using resource db"),UVM_NONE)
    endfunction

 /* task run_phase(uvm_phase phase);
        apb_tx item;
  bit access_seen;
        
        @(posedge vif.clk iff vif.rst === 1'b1);
        forever begin 
            @(vif.mon_cb);
             if (!vif.mon_cb.psel) begin
      access_seen = 0;
    end
     
            if (vif.mon_cb.psel    === 1'b1 &&
                vif.mon_cb.penable === 1'b1 &&
                vif.mon_cb.pready  === 1'b1 && access_seen === 1'b0) begin
                 access_seen = 1;                
                item           = apb_tx::type_id::create("mon_item");
                item.paddr     = vif.mon_cb.paddr;
                item.pwrite    = vif.mon_cb.pwrite;
                item.pslverr   = vif.mon_cb.pslverr;
                if (item.pwrite) begin
                    item.pwdata = vif.mon_cb.pwdata;
                    item.prdata = 8'h00;
                end else begin
                    item.pwdata = 8'h00;
                    item.prdata = vif.mon_cb.prdata;
                end
                `uvm_info("APB_MON", item.convert2string(), UVM_HIGH)
                $display("[%0t] APB MON paddr=%0h pwrite=%0b prdata=%0h",
         $time,
         vif.mon_cb.paddr,
         vif.mon_cb.pwrite,
         vif.mon_cb.prdata);

                ap_port.write(item);
       // access_seen = 1;
                
                $display("[%0t] APB MON paddr=%0h pwrite=%0b prdata=%0h",
         $time,
         vif.mon_cb.paddr,
         vif.mon_cb.pwrite,
         vif.mon_cb.prdata);
                // wait until transfer ends to avoid duplicate sampling
    //  do begin
        @(vif.mon_cb);
     // end while (vif.mon_cb.psel && vif.mon_cb.penable);
           // Clear flag when APB transfer ends
    //  if (!vif.psel || !vif.penable) begin
     //   access_seen = 0;
   //   end
      end
        end
    endtask  */

    task run_phase(uvm_phase phase);
  apb_tx item;
  bit access_seen;

  @(posedge vif.clk iff vif.rst == 1'b1);

  forever begin
    @(posedge vif.clk);

    if (!vif.rst) begin
      access_seen = 0;
    end
    else begin

      if (vif.psel && vif.penable && vif.pready && !access_seen) begin

        item = apb_tx::type_id::create("mon_item");

        item.paddr   = vif.paddr;
        item.pwrite  = vif.pwrite;
        item.pslverr = vif.pslverr;

        if (vif.pwrite) begin
          item.pwdata = vif.pwdata;
          item.prdata = 8'h00;
        end
        else begin
          item.pwdata = 8'h00;
          item.prdata = vif.prdata;   // important
        end

        $display("[%0t] APB_MON CAPTURE paddr=%0h pwrite=%0b prdata=%0h",
                 $time, item.paddr, item.pwrite, item.prdata);

        ap_port.write(item);
        access_seen = 1;
      end

      if (!vif.psel || !vif.penable) begin
        access_seen = 0;
      end

    end
  end
endtask
endclass
