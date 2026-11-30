//======================================================================
// File Name      : axi_mas_mon.sv
// Module Name    : axi_mas_mon
// Project        : AXI3
// Author         : Khush Patel
// Created On     : 2026-07-20 20:37:18
// Last Modified  : 2026-11-19 18:11:31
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
`ifndef AXI_MAS_MON_SV
`define AXI_MAS_MON_SV

class axi_mas_mon #(int ADDR_W = 32,
                    int DATA_W = 32) extends uvm_monitor;

    `uvm_component_param_utils(axi_mas_mon #(ADDR_W,DATA_W))

    virtual axi_mas_inf #(ADDR_W, DATA_W).MAS_MON_MP vinf;

    axi_mas_seq_item #(ADDR_W, DATA_W) write_q[bit[3:0]][$];
    int unsigned write_beat_index[bit[3:0]];

    axi_mas_seq_item #(ADDR_W, DATA_W) read_q[bit[3:0]][$];
    int unsigned read_beat_index[bit[3:0]];

    function new(string name="", uvm_component parent);
        super.new(name,parent);
    endfunction

    task run_phase(uvm_phase phase);
        fork
            sample_aw();
            sample_w();
            sample_b();
            sample_ar();
            sample_r();
        join
    endtask

    task sample_aw();
        axi_mas_seq_item #(ADDR_W, DATA_W) trans_h;
        bit[3:0] ID;

        forever begin
            @(vinf.mas_mon_cb iff
              (vinf.mas_mon_cb.AWVALID &&
               vinf.mas_mon_cb.AWREADY));

            ID = vinf.mas_mon_cb.AWID;
            trans_h = axi_mas_seq_item #(ADDR_W, DATA_W)::type_id::create(
                      $sformatf("write_ID_%0h", ID), this);
            trans_h.transfer_type = axi_mas_seq_item #(ADDR_W,DATA_W)::WRITE;
            trans_h.AWID          = ID;
            trans_h.AWADDR        = vinf.mas_mon_cb.AWADDR;
            trans_h.AWLEN         = vinf.mas_mon_cb.AWLEN;
            trans_h.AWSIZE        = vinf.mas_mon_cb.AWSIZE;
            trans_h.AWBURST       = vinf.mas_mon_cb.AWBURST;
            trans_h.AWLOCK        = vinf.mas_mon_cb.AWLOCK;
            trans_h.AWCACHE       = vinf.mas_mon_cb.AWCACHE;
            trans_h.AWPROT        = vinf.mas_mon_cb.AWPROT;

            trans_h.WDATA = new[int'(trans_h.AWLEN) + 1];
            trans_h.WSTRB = new[int'(trans_h.AWLEN) + 1];

            if (!write_q.exists(ID) || write_q[ID].size() == 0)
                write_beat_index[ID] = 0;

            write_q[ID].push_back(trans_h);

            `uvm_info("MAS_MON_AW_CH",
                $sformatf("AW ID=%0h ADDR=%0h LEN=%0d",
                          ID, trans_h.AWADDR, trans_h.AWLEN),
                UVM_MEDIUM)

        end
    endtask

    task sample_w();
        axi_mas_seq_item #(ADDR_W, DATA_W) trans_h;
        bit [3:0] ID;
        int unsigned beat;

        forever begin
            @(vinf.mas_mon_cb iff
                (vinf.mas_mon_cb.WVALID &&
                 vinf.mas_mon_cb.WREADY));

            ID = vinf.mas_mon_cb.WID;

            if (!write_q.exists(ID)) begin
                `uvm_error("MAS_MON_W",
                    $sformatf("No AW queue exists for WID=%0h", ID))
                continue;
            end

            if (write_q[ID].size() == 0) begin
                `uvm_error("MAS_MON_W",
                    $sformatf("AW queue is empty for WID=%0h", ID))
                continue;
            end

            trans_h = write_q[ID][0];
            beat    = write_beat_index[ID];

            if (beat >= trans_h.WDATA.size()) begin
                `uvm_error("MAS_MON_W",
                    $sformatf("Beat index %0d exceeds WDATA size %0d for ID=%0h",
                              beat, trans_h.WDATA.size(), ID))
                continue;
            end

            trans_h.WDATA[beat] = vinf.mas_mon_cb.WDATA;
            trans_h.WSTRB[beat] = vinf.mas_mon_cb.WSTRB;
            trans_h.WLAST       = vinf.mas_mon_cb.WLAST;

            `uvm_info("MAS_MON_W_CH",
                $sformatf(
                    "[%0t] W ID=%0h BEAT=%0d DATA=%0h STRB=%0h WLAST=%0b",
                    $time, ID, beat,
                    trans_h.WDATA[beat],
                    trans_h.WSTRB[beat],
                    trans_h.WLAST),
                UVM_MEDIUM)

            if (vinf.mas_mon_cb.WLAST) begin

                void'(write_q[ID].pop_front());

                if (write_q[ID].size() == 0) begin
                    write_q.delete(ID);
                    write_beat_index.delete(ID);
                end
                else begin
                    write_beat_index[ID] = 0;
                end
            end
            else begin
                write_beat_index[ID] = beat + 1;
            end
        end
    endtask

    task sample_b();
        axi_mas_seq_item #(ADDR_W, DATA_W) trans_h;

        forever begin 
            @(vinf.mas_mon_cb iff
              (vinf.mas_mon_cb.BVALID &&
               vinf.mas_mon_cb.BREADY));
            trans_h = axi_mas_seq_item #(ADDR_W, DATA_W)::type_id::create("trans_h",this);

            trans_h.transfer_type = axi_mas_seq_item #(ADDR_W, DATA_W)::WRITE;
            trans_h.BID   = vinf.mas_mon_cb.BID;
            trans_h.BRESP = vinf.mas_mon_cb.BRESP;
            `uvm_info("MAS_MON_B_CH",
                        $sformatf(
                            "[%0t] B ID=%0h BRESP=%0b",
                            $time, trans_h.BID, trans_h.BRESP),
                        UVM_MEDIUM)
        end
    endtask

    task sample_ar();
        axi_mas_seq_item #(ADDR_W, DATA_W) trans_h;
        bit[3:0] ID;

        forever begin
            @(vinf.mas_mon_cb iff
              (vinf.mas_mon_cb.ARVALID &&
               vinf.mas_mon_cb.ARREADY));

            ID = vinf.mas_mon_cb.ARID;
            trans_h = axi_mas_seq_item #(ADDR_W, DATA_W)::type_id::create(
                      $sformatf("write_ID_%0h", ID), this);
            trans_h.transfer_type = axi_mas_seq_item #(ADDR_W,DATA_W)::READ;
            trans_h.ARID          = ID;
            trans_h.ARADDR        = vinf.mas_mon_cb.ARADDR;
            trans_h.ARLEN         = vinf.mas_mon_cb.ARLEN;
            trans_h.ARSIZE        = vinf.mas_mon_cb.ARSIZE;
            trans_h.ARBURST       = vinf.mas_mon_cb.ARBURST;
            trans_h.ARLOCK        = vinf.mas_mon_cb.ARLOCK;
            trans_h.ARCACHE       = vinf.mas_mon_cb.ARCACHE;
            trans_h.ARPROT        = vinf.mas_mon_cb.ARPROT;

            trans_h.RDATA = new[int'(trans_h.ARLEN) + 1];

            if (!read_q.exists(ID) || read_q[ID].size() == 0)
                read_beat_index[ID] = 0;

            read_q[ID].push_back(trans_h);

            `uvm_info("MAS_MON_AR_CH",
                $sformatf("AR ID=%0h ADDR=%0h LEN=%0d",
                          ID, trans_h.ARADDR, trans_h.ARLEN),
                UVM_MEDIUM)
        end
    endtask

    task sample_r();
        axi_mas_seq_item #(ADDR_W, DATA_W) trans_h;
        bit [3:0] ID;
        int unsigned beat;

        forever begin
            @(vinf.mas_mon_cb iff
                (vinf.mas_mon_cb.RVALID &&
                 vinf.mas_mon_cb.RREADY));

            ID = vinf.mas_mon_cb.RID;

            if (!read_q.exists(ID)) begin
                `uvm_error("MAS_MON_R",
                    $sformatf("No AR queue exists for RID=%0h", ID))
                continue;
            end

            if (read_q[ID].size() == 0) begin
                `uvm_error("MAS_MON_R",
                    $sformatf("AR queue is empty for RID=%0h", ID))
                continue;
            end

            trans_h = read_q[ID][0];
            beat    = read_beat_index[ID];

            if (beat >= trans_h.RDATA.size()) begin
                `uvm_error("MAS_MON_R",
                    $sformatf("Beat index %0d exceeds RDATA size %0d for RID=%0h",
                              beat, trans_h.RDATA.size(), ID))
                continue;
            end

            trans_h.RDATA[beat] = vinf.mas_mon_cb.RDATA;
            trans_h.RRESP       = vinf.mas_mon_cb.RRESP;
            trans_h.RLAST       = vinf.mas_mon_cb.RLAST;

            `uvm_info("MAS_MON_R_CH",
                $sformatf(
                    "[%0t] R ID=%0h BEAT=%0d DATA=%0h RRESP=%0b RLAST=%0b",
                    $time, ID, beat,
                    trans_h.RDATA[beat],
                    trans_h.RRESP,
                    trans_h.RLAST),
                UVM_MEDIUM)

            if (vinf.mas_mon_cb.RLAST) begin
                void'(read_q[ID].pop_front());

                if (read_q[ID].size() == 0) begin
                    read_q.delete(ID);
                    read_beat_index.delete(ID);
                end
                else begin
                    read_beat_index[ID] = 0;
                end
            end
            else begin
                read_beat_index[ID] = beat + 1;
            end
        end
    endtask
endclass
`endif

