//======================================================================
// File Name      : axi_strb_seqs.sv
// Module Name    : axi_strb_seqs
// Project        : AXI3
// Author         : Khush Patel
// Created On     : 2026-10-14 12:20:55
// Last Modified  : 2026-11-19 18:13:00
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
`ifndef AXI_STRB_SEQS_SV
`define AXI_STRB_SEQS_SV

class axi_strb_seqs extends axi_mas_base_seqs;

    `uvm_object_utils(axi_strb_seqs)

//    int no_itr = 3;

    function new(string name = "axi_strb_seqs");
        super.new(name);
    endfunction

    task body();

        `uvm_info("WSTRB_TEST", "Starting directed WSTRB tests", UVM_LOW)

        // CASE 1: Full-width INCR
        write(0, 2, 'h1000, 2'b01);

        // CASE 2: 1-byte transfer
        write(0, 0, 'h1002, 2'b01);

        // CASE 3: 2-byte transfer
        write(0, 1, 'h1002, 2'b01);

        // CASE 4: 1-byte INCR burst, 4 beats
        write(3, 0, 'h1000, 2'b01);

        // CASE 5: Unaligned full-width INCR burst
        write(1, 2, 'h1001, 2'b01);

        // CASE 6: Unaligned full-width FIXED burst
        write(1, 2, 'h1001, 2'b00);

        // CASE 7: Sparse strobe
        write(0, 2, 'h1000, 2'b01, 1'b1, 4'b0101);

        // Wait for all 7 write transactions to complete
        wait_for_trans_done(7);

        `uvm_info("WSTRB_TEST", "All directed WSTRB tests completed", UVM_LOW)

    endtask

    task write(
        input bit [7:0] awlen,
        input bit [2:0] awsize,
        input bit [`MAS_ADDR_W-1:0] awaddr,
        input bit [1:0] burst,
        input bit sparse_en = 1'b0,
        input bit [`MAS_DATA_W/8-1:0] pattern = '1
    );
     /*   BURST_TYPE_E burst_sel;

        case (burst)
            2'b00: burst_sel = FIXED;
            2'b01: burst_sel = INCR;
            2'b10: burst_sel = WRAP;
            default: begin
                `uvm_fatal(
                    "WSTRB_BURST",
                    "Invalid AXI burst encoding: 2'b11 is reserved."
                )
            end
        endcase
*/
        req = axi_mas_seq_item #(`MAS_ADDR_W, `MAS_DATA_W)::
              type_id::create("req");

        start_item(req);

        if (!req.randomize() with {
            transfer_type == WRITE;
            AWADDR  == local::awaddr;
            AWLEN   == local::awlen;
            AWSIZE  == local::awsize;
            AWBURST == local::burst;

            AWID inside {[1:15]};
            sparse_mode    == local::sparse_en;
            sparse_pattern == local::pattern;
        }) begin
            `uvm_fatal(
                "WSTRB_WRITE",
                "Randomization failed in WSTRB write sequence."
            )
        end

        addr_q.push_back(req.AWADDR);

        `uvm_info(
            "WSTRB_WRITE",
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
                "WSTRB_BEAT",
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

    task read(
        input bit [7:0] arlen,
        input bit [2:0] arsize,
        input bit [`MAS_ADDR_W-1:0] araddr,
        input bit [1:0] burst
    );

   /*     BURST_TYPE_E burst_sel;

        case (burst)
            2'b00: burst_sel = FIXED;
            2'b01: burst_sel = INCR;
            2'b10: burst_sel = WRAP;
            default: begin
                `uvm_fatal(
                    "WSTRB_READ",
                    "Invalid AXI burst encoding: 2'b11 is reserved."
                )
            end
        endcase
*/
        req = axi_mas_seq_item #(`MAS_ADDR_W, `MAS_DATA_W)::
              type_id::create("req");

        start_item(req);

        if (!req.randomize() with {
            transfer_type == READ;
            ARADDR  == local::araddr;
            ARLEN   == local::arlen;
            ARSIZE  == local::arsize;
            ARBURST == local::burst;

            ARID inside {[1:15]};
        }) begin
            `uvm_fatal(
                "WSTRB_READ",
                "Randomization failed in WSTRB read sequence."
            )
        end

        `uvm_info(
            "WSTRB_READ",
            $sformatf(
                "[%0t] READ ADDR=%0h ID=%0h LEN=%0d SIZE=%0d BURST=%0d",
                $time,
                req.ARADDR,
                req.ARID,
                req.ARLEN,
                req.ARSIZE,
                req.ARBURST
            ),
            UVM_MEDIUM
        )

        finish_item(req);

    endtask

endclass

`endif

