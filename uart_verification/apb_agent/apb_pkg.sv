package apb_pkg;
    

	parameter ADDR_WIDTH=32;	      //address width
	parameter DATA_WIDTH=32;	      //data width
	parameter SLV_REG_DEPTH=16;	      //slave register memory depth
	localparam BYTES_PER_WORD= DATA_WIDTH/8;
	localparam TOTAL_BYTES=SLV_REG_DEPTH * BYTES_PER_WORD;
    
endpackage
