
`ifndef AXI_SLV_DRV_SV
`define AXI_SLV_DRV_SV

class axi_slv_drv #(int ADDR_W = 32,
                    int DATA_W = 32)
    extends uvm_driver #(
        axi_slv_seq_item #(ADDR_W, DATA_W),
        axi_slv_seq_item #(ADDR_W, DATA_W)
    );

    `uvm_component_param_utils(axi_slv_drv #(ADDR_W, DATA_W))

    virtual axi_slv_inf #(ADDR_W, DATA_W).SLV_DRV_MP vinf;

    typedef axi_slv_seq_item #(ADDR_W, DATA_W) item_t;

    item_t rsp_write_q[$];
    item_t data_read_q[$];

    function new(string name = "axi_slv_drv",
                 uvm_component parent = null);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        if (vinf == null)
            `uvm_fatal("SLV_DRV", "Virtual interface is not configured")

        fork
            collect_sequence_items();
            addr_write();
            data_write();
            rsp_write();
            addr_read();
            data_read();
        join
    endtask

    task collect_sequence_items();
        item_t item;

        forever begin
            seq_item_port.get_next_item(item);

            case (item.transfer_type)
                item_t::WRITE:
                    rsp_write_q.push_back(item);

                item_t::READ:
                    data_read_q.push_back(item);

                item_t::SWR: begin
                    rsp_write_q.push_back(item);
                    data_read_q.push_back(item);
                end

                default:
                    `uvm_error("SLV_DRV",
                        "Unsupported transfer_type received")
            endcase

            seq_item_port.item_done();
        end
    endtask

    // Independent channel readiness.
    task addr_write();
        forever begin
            @(vinf.slv_drv_cb);
            vinf.slv_drv_cb.AWREADY <= 1'b1;
        end
    endtask

    task data_write();
        forever begin
            @(vinf.slv_drv_cb);
            vinf.slv_drv_cb.WREADY <= 1'b1;
        end
    endtask

    task addr_read();
        forever begin
            @(vinf.slv_drv_cb);
            vinf.slv_drv_cb.ARREADY <= 1'b1;
        end
    endtask

    // Drive B response and keep it stable until BVALID && BREADY.
    task rsp_write();
        item_t trans_h;

        forever begin
            wait (rsp_write_q.size() != 0);
            trans_h = rsp_write_q.pop_front();

            @(vinf.slv_drv_cb);
            vinf.slv_drv_cb.BID    <= trans_h.BID;
            vinf.slv_drv_cb.BRESP  <= trans_h.BRESP;
            vinf.slv_drv_cb.BVALID <= 1'b1;

            do begin
                @(vinf.slv_drv_cb);
            end while (!vinf.slv_drv_cb.BREADY);

            `uvm_info("SLV_DRV_B_CH",
                $sformatf("B handshake: ID=%0d BRESP=%0d",
                          trans_h.BID, trans_h.BRESP),
                UVM_MEDIUM)

            vinf.slv_drv_cb.BVALID <= 1'b0;
            vinf.slv_drv_cb.BID    <= '0;
            vinf.slv_drv_cb.BRESP  <= '0;
        end
    endtask

    // Drive each read-data beat until accepted.
task data_read();
    item_t trans_h;
    bit last_beat;

    forever begin
        wait (data_read_q.size() != 0);
        trans_h = data_read_q.pop_front();

        foreach (trans_h.RDATA[i]) begin
            last_beat = (i == trans_h.RDATA.size() - 1);

            vinf.slv_drv_cb.RID    <= trans_h.RID;
            vinf.slv_drv_cb.RDATA  <= trans_h.RDATA[i];
            vinf.slv_drv_cb.RRESP  <= trans_h.RRESP;
            vinf.slv_drv_cb.RLAST  <= last_beat;
            vinf.slv_drv_cb.RVALID <= 1'b1;

            do begin
                @(vinf.slv_drv_cb);
            end while (!vinf.slv_drv_cb.RREADY);

            `uvm_info("SLV_DRV_R_CH",
                $sformatf(
                    "R handshake: ID=%0d BEAT=%0d DATA=%0h LAST=%0b",
                    trans_h.RID, i, trans_h.RDATA[i], last_beat
                ),
                UVM_MEDIUM)
        end

        vinf.slv_drv_cb.RVALID <= 1'b0;
        vinf.slv_drv_cb.RLAST  <= 1'b0;
        vinf.slv_drv_cb.RID    <= '0;
        vinf.slv_drv_cb.RRESP  <= '0;
    end
endtask
endclass

`endif

