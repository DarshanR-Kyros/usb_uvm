class serial_agt_config extends uvm_object;
`uvm_object_utils(serial_agt_config)
 virtual uart_if vif;

uvm_active_passive_enum is_active = UVM_ACTIVE;

function new(string name = "serial_agt_config");
super.new(name);
endfunction

endclass
