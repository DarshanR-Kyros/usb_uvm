class serial_agent extends uvm_agent;
`uvm_component_utils(serial_agent)

serial_agt_config w_cfg;

//serial_driver w_dv;
serial_monitor w_mn;
uart_slave_model slave_model;
//serial_seqr w_sr;

function new(string name ="serial_agent",uvm_component parent);
super.new(name,parent);
endfunction

function void build_phase (uvm_phase phase);
super.build_phase(phase);
if(! uvm_config_db #(serial_agt_config) :: get(this,"","serial_agt_config",w_cfg))
    `uvm_fatal(get_full_name(),"cannot get() w_cfg from uvm_config_db")
slave_model=uart_slave_model::type_id::create("slave_model",this);
slave_model.w_cfg = w_cfg;
w_mn=serial_monitor::type_id::create("w_mn",this);
w_mn.w_cfg = w_cfg;

endfunction

function void connect_phase(uvm_phase phase);
/*if(w_cfg.is_active == UVM_ACTIVE)
    begin
    w_dv.seq_item_port.connect(w_sr.seq_item_export);
    end*/
// w_dv.slave = slave_model;
 w_mn.slave_ref = slave_model;
endfunction

endclass

