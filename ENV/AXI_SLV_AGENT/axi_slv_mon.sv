//======================================================================
// File Name      : axi_slv_mon.sv
// Module Name    : axi_slv_mon
// Project        : AXI3
// Author         : Khush Patel
// Created On     : 2026-07-20 20:37:18
// Last Modified  : 2026-11-19 17:17:48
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
`ifndef AXI_SLV_MON_SV
`define AXI_SLV_MON_SV

class axi_slv_mon #(int ADDR_W = 32,
                    int DATA_W = 32) extends uvm_monitor;

    `uvm_component_param_utils(axi_slv_mon #(ADDR_W, DATA_W))

    virtual axi_slv_inf #(ADDR_W, DATA_W).SLV_MON_MP vinf;

    uvm_analysis_port #(axi_slv_seq_item #(ADDR_W, DATA_W)) req_collect_port;

    axi_slv_seq_item #(ADDR_W, DATA_W) write_q[bit[3:0]][$];
    int unsigned write_beat_index[bit[3:0]];

    axi_slv_seq_item #(ADDR_W, DATA_W) read_rsp_q[bit[3:0]][$];
    int unsigned read_beat_index[bit[3:0]];

    typedef struct packed {
        bit [DATA_W-1:0]   data;
        bit [DATA_W/8-1:0] strb;
        bit                last;
    } wbeat_t;

    wbeat_t pending_w[bit[3:0]][$];

    function new(string name = "axi_slv_mon",
                 uvm_component parent = null);
        super.new(name, parent);
        req_collect_port = new("req_collect_port", this);
    endfunction

    function bit decode_burst(
        input bit [1:0] raw,
        output axi_slv_seq_item #(ADDR_W, DATA_W)::BURST_TYPE burst
    );
        case (raw)
            2'b00: begin
                burst = axi_slv_seq_item #(ADDR_W, DATA_W)::BURST_TYPE'(0);
                return 1;
            end

            2'b01: begin
                burst = axi_slv_seq_item #(ADDR_W, DATA_W)::BURST_TYPE'(1);
                return 1;
            end

            2'b10: begin
                burst = axi_slv_seq_item #(ADDR_W, DATA_W)::BURST_TYPE'(2);
                return 1;
            end

            default: begin
                `uvm_error("SLV_MON_BURST",
                    $sformatf("Reserved burst encoding %b", raw))
                return 0;
            end
        endcase
    endfunction

    task run_phase(uvm_phase phase);
        if (vinf == null)
            `uvm_fatal("SLV_MON_VIF",
                       "Slave monitor virtual interface is not configured")

        fork
            sample_aw();
            sample_w();
            sample_b();
            sample_ar();
            sample_r();
        join
    endtask

    task sample_aw();
        bit [3:0] ID;
        axi_slv_seq_item #(ADDR_W, DATA_W) trans_h;
        bit [1:0] raw_burst;

        forever begin
            @(vinf.slv_mon_cb iff
                (vinf.slv_mon_cb.AWVALID &&
                 vinf.slv_mon_cb.AWREADY));

            ID        = vinf.slv_mon_cb.AWID;
            raw_burst = vinf.slv_mon_cb.AWBURST;

            trans_h = axi_slv_seq_item #(ADDR_W, DATA_W)::type_id::create(
                    $sformatf("write_ID_%0h", ID), this);

            trans_h.transfer_type = axi_slv_seq_item #(ADDR_W, DATA_W)::WRITE;
            trans_h.AWID          = ID;
            trans_h.AWADDR        = vinf.slv_mon_cb.AWADDR;
            trans_h.AWLEN         = vinf.slv_mon_cb.AWLEN;
            trans_h.AWSIZE        = vinf.slv_mon_cb.AWSIZE;
            trans_h.AWLOCK        = vinf.slv_mon_cb.AWLOCK;
            trans_h.AWCACHE       = vinf.slv_mon_cb.AWCACHE;
            trans_h.AWPROT        = vinf.slv_mon_cb.AWPROT;

            if (!decode_burst(raw_burst, trans_h.AWBURST))
                continue;

            trans_h.WDATA = new[int'(trans_h.AWLEN) + 1];
            trans_h.WSTRB = new[int'(trans_h.AWLEN) + 1];

            if (!write_q.exists(ID) || write_q[ID].size() == 0)
                write_beat_index[ID] = 0;

            write_q[ID].push_back(trans_h);

            `uvm_info("SLV_MON_AW_CH",
                $sformatf(
                    "[%0t] AW ID=%0h ADDR=%0h LEN=%0d SIZE=%0d BURST=%0b",
                    $time, ID, trans_h.AWADDR, trans_h.AWLEN,
                    trans_h.AWSIZE, raw_burst),
                UVM_MEDIUM)

            drain_pending_w(ID);
        end
    endtask

    task drain_pending_w(bit [3:0] ID);
        wbeat_t wb;

        while (pending_w.exists(ID) &&
               pending_w[ID].size() != 0 &&
               write_q.exists(ID) &&
               write_q[ID].size() != 0) begin

            wb = pending_w[ID].pop_front();
            process_wbeat(ID, wb);

            if (pending_w.exists(ID) &&
                pending_w[ID].size() == 0)
                pending_w.delete(ID);
        end
    endtask

    task retire_write(bit [3:0] ID);
        if (write_q.exists(ID) && write_q[ID].size() != 0)
            void'(write_q[ID].pop_front());

        if (!write_q.exists(ID) || write_q[ID].size() == 0) begin
            write_q.delete(ID);
            write_beat_index.delete(ID);
        end
        else begin
            write_beat_index[ID] = 0;
        end
    endtask

    task process_wbeat(bit [3:0] ID, wbeat_t wb);
        axi_slv_seq_item #(ADDR_W, DATA_W) trans_h;
        int unsigned beat;

        if (!write_q.exists(ID) || write_q[ID].size() == 0) begin
            `uvm_error("SLV_MON_NO_AW",
                $sformatf("No write transaction available for WID=%0h", ID))
            return;
        end

        trans_h   = write_q[ID][0];
        beat = write_beat_index[ID];

        if (beat >= trans_h.WDATA.size()) begin
            `uvm_error("SLV_MON_EXTRA_BEAT",
                $sformatf(
                    "Too many W beats for ID=%0h ADDR=%0h AWLEN=%0d",
                    ID, trans_h.AWADDR, trans_h.AWLEN))

            if (wb.last)
                retire_write(ID);

            return;
        end

        trans_h.WID         = ID;
        trans_h.WDATA[beat] = wb.data;
        trans_h.WSTRB[beat] = wb.strb;
        trans_h.WLAST       = wb.last;

        `uvm_info("SLV_MON_W_CH",
            $sformatf(
                "[%0t] W ID=%0h BEAT=%0d DATA=%0h STRB=%0h WLAST=%0b",
                $time, ID, beat, wb.data, wb.strb, wb.last),
            UVM_MEDIUM)

        if (wb.last) begin
            if ((beat + 1) != trans_h.WDATA.size()) begin
                `uvm_error("SLV_MON_EARLY_WLAST",
                    $sformatf(
                        "WLAST at beat %0d; expected %0d beats for ID=%0h",
                        beat, trans_h.WDATA.size(), ID))
            end

            req_collect_port.write(trans_h);
            retire_write(ID);
        end
        else begin
            if ((beat + 1) == trans_h.WDATA.size()) begin
                `uvm_error("SLV_MON_MISSING_WLAST",
                    $sformatf(
                        "Expected WLAST on final beat %0d for ID=%0h",
                        beat, ID))
            end

            write_beat_index[ID] = beat + 1;
        end
    endtask

    task sample_w();
        bit [3:0] ID;
        wbeat_t wb;

        forever begin
            @(vinf.slv_mon_cb iff
                (vinf.slv_mon_cb.WVALID &&
                 vinf.slv_mon_cb.WREADY));

            ID      = vinf.slv_mon_cb.WID;
            wb.data = vinf.slv_mon_cb.WDATA;
            wb.strb = vinf.slv_mon_cb.WSTRB;
            wb.last = vinf.slv_mon_cb.WLAST;

            if (!write_q.exists(ID) || write_q[ID].size() == 0) begin
                pending_w[ID].push_back(wb);

                `uvm_info("SLV_MON_W_BUFFER",
                    $sformatf(
                        "[%0t] Buffered W beat: WID=%0h DATA=%0h WLAST=%0b",
                        $time, ID, wb.data, wb.last),
                    UVM_MEDIUM)
            end
            else begin
                process_wbeat(ID, wb);
            end
        end
    endtask

    task sample_b();
        axi_slv_seq_item #(ADDR_W, DATA_W) trans_h;

        forever begin 
            @(vinf.slv_mon_cb iff
              (vinf.slv_mon_cb.BVALID &&
               vinf.slv_mon_cb.BREADY));
            trans_h = axi_slv_seq_item #(ADDR_W, DATA_W)::type_id::create("trans_h",this);

            trans_h.transfer_type = axi_slv_seq_item #(ADDR_W, DATA_W)::WRITE;
            trans_h.BID   = vinf.slv_mon_cb.BID;
            trans_h.BRESP = vinf.slv_mon_cb.BRESP;
            `uvm_info("SLV_MON_B_CH",
                        $sformatf(
                            "[%0t] B ID=%0h BRESP=%0b",
                            $time, trans_h.BID, trans_h.BRESP),
                        UVM_MEDIUM)
        end
    endtask

    task sample_ar();
        bit [3:0] ID;
        bit [1:0] raw_burst;
        axi_slv_seq_item #(ADDR_W, DATA_W) trans_h;
        axi_slv_seq_item #(ADDR_W, DATA_W) rsp;

        forever begin
            @(vinf.slv_mon_cb iff
                (vinf.slv_mon_cb.ARVALID &&
                 vinf.slv_mon_cb.ARREADY));

            ID        = vinf.slv_mon_cb.ARID;
            raw_burst = vinf.slv_mon_cb.ARBURST;

            trans_h = axi_slv_seq_item #(ADDR_W, DATA_W)::type_id::create(
                    $sformatf("read_ID_%0h", ID), this);

            trans_h.transfer_type = axi_slv_seq_item #(ADDR_W, DATA_W)::READ;
            trans_h.ARID          = ID;
            trans_h.ARADDR        = vinf.slv_mon_cb.ARADDR;
            trans_h.ARLEN         = vinf.slv_mon_cb.ARLEN;
            trans_h.ARSIZE        = vinf.slv_mon_cb.ARSIZE;
            trans_h.ARLOCK        = vinf.slv_mon_cb.ARLOCK;
            trans_h.ARCACHE       = vinf.slv_mon_cb.ARCACHE;
            trans_h.ARPROT        = vinf.slv_mon_cb.ARPROT;

            if (!decode_burst(raw_burst, trans_h.ARBURST))
                continue;

            `uvm_info("SLV_MON_AR_CH",
                $sformatf(
                    "[%0t] AR ID=%0h ADDR=%0h LEN=%0d SIZE=%0d BURST=%0b",
                    $time, ID, trans_h.ARADDR, trans_h.ARLEN,
                    trans_h.ARSIZE, raw_burst),
                UVM_MEDIUM)

            rsp = axi_slv_seq_item #(ADDR_W, DATA_W)::type_id::create(
                  $sformatf("read_rsp_ID_%0h", ID), this);

            rsp.transfer_type = axi_slv_seq_item #(ADDR_W, DATA_W)::READ;
            rsp.RID           = ID;
            rsp.ARLEN         = trans_h.ARLEN;
            rsp.RDATA         = new[int'(trans_h.ARLEN)+1];

            read_rsp_q[ID].push_back(rsp);

            req_collect_port.write(trans_h);
        end
    endtask


    task sample_r();
        bit [3:0] ID;
        int unsigned beat;
        axi_slv_seq_item #(ADDR_W, DATA_W) trans_h;

        forever begin
            @(vinf.slv_mon_cb iff
                (vinf.slv_mon_cb.RVALID &&
                 vinf.slv_mon_cb.RREADY));

            ID = vinf.slv_mon_cb.RID;

            // Check that an AR transaction exists for this RID.
            if (!read_rsp_q.exists(ID) ||
                read_rsp_q[ID].size() == 0) begin

                `uvm_error("SLV_MON_NO_AR",
                    $sformatf(
                        "R response received without queued AR: RID=%0h",
                        ID))
                continue;
            end

            // Initialize the beat counter for a new read transaction.
            if (!read_beat_index.exists(ID))
                read_beat_index[ID] = 0;

            trans_h = read_rsp_q[ID][0];
            beat    = read_beat_index[ID];

            if (beat >= trans_h.RDATA.size()) begin
                `uvm_error("SLV_MON_EXTRA_R",
                    $sformatf(
                        "Extra R beat: RID=%0h BEAT=%0d",
                        ID, beat))
                continue;
            end

            trans_h.RDATA[beat] = vinf.slv_mon_cb.RDATA;
            trans_h.RRESP       = vinf.slv_mon_cb.RRESP;
            trans_h.RLAST       = vinf.slv_mon_cb.RLAST;

            `uvm_info("SLV_MON_R_CH",
                $sformatf(
                    "[%0t] R ID=%0h BEAT=%0d DATA=%0h RRESP=%0b RLAST=%0b",
                    $time, ID, beat, trans_h.RDATA[beat],
                    trans_h.RRESP, trans_h.RLAST),
                UVM_MEDIUM)

            if (vinf.slv_mon_cb.RLAST) begin

                if ((beat + 1) != trans_h.RDATA.size())
                    `uvm_warning("SLV_MON_RLAST",
                        $sformatf(
                            "RLAST at beat %0d; expected %0d beats for RID=%0h",
                            beat, trans_h.RDATA.size(), ID))

                void'(read_rsp_q[ID].pop_front());

                if (read_rsp_q[ID].size() == 0)
                    read_rsp_q.delete(ID);

                read_beat_index.delete(ID);
            end
            else begin
                read_beat_index[ID] = beat + 1;
            end
        end
    endtask


endclass

`endif

