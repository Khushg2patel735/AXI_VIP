//======================================================================
// File Name      : axi_sanity_seqs.sv
// Module Name    : axi_sanity_seqs
// Project        : AXI3
// Author         : Khush Patel
// Created On     : 2026-07-30 22:54:42
// Last Modified  : 2026-11-19 18:12:41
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
`ifndef AXI_SANITY_SEQS_SV
`define AXI_SANITY_SEQS_SV

class axi_sanity_seqs extends axi_mas_base_seqs;

    `uvm_object_utils(axi_sanity_seqs)

    int no_itr = 4;

    function new(string name = "axi_sanity_seqs");
        super.new(name);
    endfunction

    task body();
        repeat (no_itr)
            write();

        wait_for_trans_done(no_itr);

        repeat (no_itr)
            read();

        wait_for_trans_done(no_itr);

        #20;
    endtask

    task write();
        req = axi_mas_seq_item #(`MAS_ADDR_W, `MAS_DATA_W)::
              type_id::create("req");

        start_item(req);

        if (!req.randomize() with {
            transfer_type == WRITE;
            AWADDR inside {
                'h1000,
                'h1004,
                'h1008,
                'h100c,
                'h1010
            };
            AWBURST == INCR;
            AWID inside {[1:15]};
            sparse_mode == 0;
        }) begin
            `uvm_fatal(
                "SANITY_SEQS_WRITE",
                "Randomization failed in sanity sequence."
            )
        end

        addr_q.push_back(req.AWADDR);

        `uvm_info(
            "SANITY_WRITE",
            $sformatf(
                "[%0t] WRITE ADDR=%0h ID=%0h LEN=%0d SIZE=%0d BURST=%0d",
                $time,
                req.AWADDR,
                req.AWID,
                req.AWLEN,
                req.AWSIZE,
                req.AWBURST
            ),
            UVM_MEDIUM
        )

        foreach (req.WSTRB[beat]) begin
            `uvm_info(
                "SANITY_WSTRB",
                $sformatf(
                    "ADDR=%0h BEAT=%0d WDATA=%08h WSTRB=%04b",
                    req.AWADDR,
                    beat,
                    req.WDATA[beat],
                    req.WSTRB[beat]
                ),
                UVM_MEDIUM
            )
        end

        finish_item(req);
    endtask

    task read();
        bit [`MAS_ADDR_W-1:0] read_addr;

        if (addr_q.size() == 0) begin
            `uvm_fatal(
                "SANITY_SEQS_READ",
                "No address available for READ."
            )
        end

        read_addr = addr_q.pop_front();

        req = axi_mas_seq_item #(`MAS_ADDR_W, `MAS_DATA_W)::
              type_id::create("req");

        start_item(req);

        if (!req.randomize() with {
            transfer_type == READ;
            ARADDR  == read_addr;
//            ARLEN   == 2'b11;
//            ARSIZE  == 2'h2;
             ARBURST == INCR;
            ARID inside {[1:15]};
            sparse_mode == 0;
        }) begin
            `uvm_fatal(
                "SANITY_SEQS_READ",
                "Randomization failed in sanity sequence."
            )
        end

        finish_item(req);
    endtask

endclass

`endif
