//======================================================================
// File Name      : axi_strb_vseqs.sv
// Module Name    : axi_strb_vseqs
// Project        : AXI_VIP_13_10
// Author         : Khush Patel
// Created On     : 2026-08-02 18:56:59
// Last Modified  : 2026-10-14 17:26:37
// Language       : SystemVerilog
//
// Description    :
//
// Functionality  :
//
// Ports          :
//
// Notes          :
//
//======================================================================
`ifndef AXI_STRB_VSEQS_SV
`define AXI_STRB_VSEQS_SV

class axi_strb_vseqs extends axi_base_vseqs;

    `uvm_object_utils(axi_strb_vseqs)

    axi_strb_seqs seqs1_h;
    axi_slv_base_seqs seqs2_h;

    function new(string name="");
        super.new(name);
    endfunction

    task body();
        seqs1_h = axi_strb_seqs::type_id::create("seqs1_h");
        seqs2_h = axi_slv_base_seqs::type_id::create("seqs2_h");

        fork
        seqs2_h.start(vseqr_h.slv_seqr_h);
        join_none
        seqs1_h.start(vseqr_h.mas_seqr_h);

    endtask

endclass
`endif
