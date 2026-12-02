class serial_seq extends uvm_sequence #(serial_seq_item);

    `uvm_object_utils(serial_seq)
   
   function new(string name="serial_seq");
        super.new(name);
    endfunction
   
endclass


