//------------------------------------------------------------
// File Name   : axi_strb_test.sv
// Module Name : axi_strb_test
// Project        : AXI_VIP_13_10
// Author      : Khush Patel

// Created On  : 2026-06-23 15:11:02
// Last Mod    : 2026-06-25 12:51:49
// Language    : SystemVerilog
// Description : 
//   
// Functionality:
//   
// Ports:
//   
//   
//
// Notes:
//   
//   
//------------------------------------------------------------
`ifndef AXI_STRB_TEST_SV
`define AXI_STRB_TEST_SV

class axi_strb_test extends axi_base_test;

     `uvm_component_utils(axi_strb_test)
     axi_strb_vseqs vseqs_h;

   function new(string name="", uvm_component parent);
     super.new(name,parent);
   endfunction

   function void build_phase(uvm_phase phase);
     super.build_phase(phase);
     vseqs_h = axi_strb_vseqs::type_id::create("vseqs_h");

   endfunction

   task run_phase(uvm_phase phase);
     phase.raise_objection(this);
        vseqs_h.start(env_h.vseqr_h);
     phase.drop_objection(this);
   endtask

endclass
`endif

