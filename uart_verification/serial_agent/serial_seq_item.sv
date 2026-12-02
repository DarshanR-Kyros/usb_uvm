class serial_seq_item extends uvm_sequence_item;

        rand bit [7:0]    data;
        rand wls_e        wls;
        rand parity_e     parity;
        rand stop_e       stop;
        serial_dir_e dir;

         // Error injection flags (only used when slave drives RXD)
        rand bit inj_parity_err;
        rand bit inj_framing_err;
        rand bit inj_break;


        `uvm_object_utils_begin(serial_seq_item)
            `uvm_field_int  (data,               UVM_ALL_ON)
            `uvm_field_enum (wls_e,    wls,       UVM_ALL_ON)
            `uvm_field_enum (parity_e, parity,    UVM_ALL_ON)
            `uvm_field_enum (stop_e,   stop,      UVM_ALL_ON)
            `uvm_field_enum (serial_dir_e, dir,   UVM_ALL_ON)
            `uvm_field_int  (inj_parity_err,      UVM_ALL_ON)
            `uvm_field_int  (inj_framing_err,     UVM_ALL_ON)
            `uvm_field_int  (inj_break,           UVM_ALL_ON)
        `uvm_object_utils_end
 
        
        
        // Default: clean 8-N-1
        constraint c_clean {
            wls            == WLS_8;
            parity         == PAR_NONE;
            stop           == STOP_1;
            inj_parity_err  == 0;
            inj_framing_err == 0;
            inj_break       == 0;
        }
 
        function new(string name = "serial_seq_item");
            super.new(name);
        endfunction
 
        function string convert2string();
            return $sformatf(
                "%s DATA=0x%02h WLS=%s PAR=%s STOP=%s PE=%0b FE=%0b BRK=%0b",
                dir.name(), data, wls.name(), parity.name(), stop.name(),
                inj_parity_err, inj_framing_err, inj_break);
        endfunction
    endclass : serial_seq_item
