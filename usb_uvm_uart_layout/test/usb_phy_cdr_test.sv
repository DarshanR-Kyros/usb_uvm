// The common CDR plan test covers nominal packets and legal timing offsets.
class usb_phy_cdr_test extends usb_phy_cdr_plan_test;
  `uvm_component_utils(usb_phy_cdr_test)
  function new(string name="usb_phy_cdr_test",uvm_component parent=null);
    super.new(name,parent);
  endfunction
endclass
