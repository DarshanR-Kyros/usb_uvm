 
`timescale 1ns/1ps
package uart_test_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"
    // =========================================================================
    // UART1 register address map  (match your actual RTL)
    // =========================================================================
    parameter bit [7:0] ADDR_THR  = 8'h00;  // TX Holding Reg  (pwrite=1)
    parameter bit [7:0] ADDR_RBR  = 8'h00;  // RX Buffer  Reg  (pwrite=0)
    parameter bit [7:0] ADDR_IER  = 8'h04;  // Interrupt Enable
    parameter bit [7:0] ADDR_FCR  = 8'h08;  // FIFO Control    (pwrite=1)
    parameter bit [7:0] ADDR_IIR  = 8'h08;  // Int ID Register (pwrite=0)
    parameter bit [7:0] ADDR_LCR  = 8'h0C;  // Line Control
    parameter bit [7:0] ADDR_MCR  = 8'h10;  // Modem Control
    parameter bit [7:0] ADDR_LSR  = 8'h14;  // Line Status     (read-only)
    parameter bit [7:0] ADDR_MSR  = 8'h18;  // Modem Status    (read-only)
    parameter bit [7:0] ADDR_SCR  = 8'h1C;  // Scratch Pad
    parameter bit [7:0] ADDR_DLL  = 8'h20;  // Divisor LSB     (DLAB=1)
    parameter bit [7:0] ADDR_DLH  = 8'h24;  // Divisor MSB     (DLAB=1) 
    parameter bit [7:0] ADDR_MDR  =  8'h34;  // Oversampling     
    parameter bit [7:0] ADDR_INVALID  =  8'hCF;  // INVALID     

    // LSR bit positions
    parameter int LSR_DR     = 0; // Data Ready
    parameter int LSR_OE     = 1; // Overrun Error
    parameter int LSR_PE     = 2; // Parity  Error
    parameter int LSR_FE     = 3; // Framing Error
    parameter int LSR_BI     = 4; // Break Indicator
    parameter int LSR_THRE   = 5; // TX Holding Reg Empty
    parameter int LSR_TEMT   = 6; // TX Empty (shift reg + holding reg)
    parameter int LSR_TFULL  = 8; // TX FULL
    // FIFO depth (TL16C550 compatible)
    parameter int FIFO_DEPTH = 16;

    // RTL
        parameter CLK_FREQ = 50_000_000;
		parameter BAUD_RATE  = 115200;
		parameter WIDTH      = 8;
		parameter REG_WIDTH=8;
 		parameter DEPTH      = 16;
		parameter ADDR_WIDTH = 8;
		parameter OUT_WIDTH = 32;

 
  //   parameter ADDR_WIDTH=32;	      //address width
	   parameter DATA_WIDTH=8;	      //data width
	   parameter SLV_REG_DEPTH=16;	      //slave register memory depth
	   localparam BYTES_PER_WORD= DATA_WIDTH/8;
	   localparam TOTAL_BYTES=SLV_REG_DEPTH * BYTES_PER_WORD;

    // =========================================================================
    // Enumerations
    // =========================================================================
    typedef enum bit [1:0] {
        WLS_5 = 2'b00,
        WLS_6 = 2'b01,
        WLS_7 = 2'b10,
        WLS_8 = 2'b11
    } wls_e;
 
    typedef enum bit [2:0] {
        PAR_NONE  = 3'b000,
        PAR_ODD   = 3'b001,
        PAR_EVEN  = 3'b011,
        PAR_MARK  = 3'b101,
        PAR_SPACE = 3'b111
    } parity_e;
 
    typedef enum bit {
        STOP_1   = 1'b0,
        STOP_2   = 1'b1   // 1.5 for 5-bit word, 2 for 6/7/8-bit
    } stop_e;
 
    typedef enum bit {
        OSM_16X = 1'b0,
        OSM_13X = 1'b1
    } osm_e;
 
    // Who is driving the serial line in this transaction
    typedef enum { DIR_SLAVE_TO_DUT, DIR_DUT_TO_SLAVE } serial_dir_e;

    `include "../serial_agent/serial_seq_item.sv"
    `include "../serial_agent/serial_agt_config.sv"
    `include "../serial_agent/uart_slave_model.sv"
  //  `include "../serial_agent/serial_driver.sv"
    `include "../serial_agent/serial_monitor.sv"
  //  `include "../serial_agent/serial_seqr.sv"
    `include "../serial_agent/serial_agent.sv"
   // `include "../serial_agent/serial_seq.sv"


   // `include "../apb_agent/apb_pkg.sv"
   // import apb_pkg::*;    
    `include "../apb_agent/apb_tx.sv"
    `include "../apb_agent/apb_common.sv"
    `include "../apb_agent/apb_driver.sv"
    `include "../apb_agent/apb_monitor.sv"
    `include "../apb_agent/apb_sqr.sv"
    `include "../apb_agent/apb_agent.sv"
    `include "../apb_agent/apb_sequence.sv"


   // `include "../env/vseqr.sv"
   // `include "../env/vseq.sv"
    `include "../env/uart_sb.sv"
   `include "../env/uart_cov.sv"


    `include "../env/env.sv"
    `include "../test/uart_test.sv"

endpackage

