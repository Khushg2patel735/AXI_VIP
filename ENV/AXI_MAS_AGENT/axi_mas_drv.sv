//======================================================================
// File Name      : axi_mas_drv.sv
// Module Name    : axi_mas_drv
// Project        : AXI3
// Author         : Khush Patel
// Language       : SystemVerilog
//
// Description    : AXI Master Driver
//
// Functionality  :
//   - Separate queue for each AXI channel
//   - Supports pipelined channel operation
//   - Handles B/R responses
//   - Generates sequence responses using put_response()
//   - Uses ev for non-pipelined transaction completion
//
//======================================================================
`ifndef AXI_MAS_DRV_SV
`define AXI_MAS_DRV_SV
class axi_mas_drv #(int ADDR_W = 32,
                    int DATA_W = 32)
    extends uvm_driver #(
        axi_mas_seq_item #(ADDR_W,DATA_W),
        axi_mas_seq_item #(ADDR_W,DATA_W)
    );
    `uvm_component_param_utils(axi_mas_drv #(ADDR_W,DATA_W))
    virtual axi_mas_inf #(ADDR_W,DATA_W) vinf;
    event ev;
    axi_mas_seq_item #(ADDR_W,DATA_W) addr_write_q [$];
    axi_mas_seq_item #(ADDR_W,DATA_W) data_write_q [$];
    axi_mas_seq_item #(ADDR_W,DATA_W) rsp_write_q  [$];
    axi_mas_seq_item #(ADDR_W,DATA_W) addr_read_q  [$];
    axi_mas_seq_item #(ADDR_W,DATA_W) data_read_q  [$];
    axi_mas_config mas_cfg_h;
    function new(string name="", uvm_component parent);
        super.new(name,parent);
    endfunction
    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        mas_cfg_h =
            axi_mas_config::type_id::create("mas_cfg_h");
        if(!uvm_config_db #(axi_mas_config)::get(
                this,
                "",
                "mas_cfg_h",
                mas_cfg_h))
        begin
            `uvm_error(
                "MAS_CFG",
                "MAS config fail to get"
            )
        end
    endfunction
    task run_phase(uvm_phase phase);
        axi_mas_seq_item #(ADDR_W,DATA_W) req;
        fork
            forever begin
                seq_item_port.get_next_item(req);
                case(req.transfer_type)
                    axi_mas_seq_item#(ADDR_W,DATA_W)::WRITE:
                    begin
                        addr_write_q.push_back(req);
                        data_write_q.push_back(req);
                        rsp_write_q.push_back(req);
                    end
                    axi_mas_seq_item#(ADDR_W,DATA_W)::READ:
                    begin
                        addr_read_q.push_back(req);
                        data_read_q.push_back(req);
                    end
                    axi_mas_seq_item#(ADDR_W,DATA_W)::SWR:
                    begin
                        addr_write_q.push_back(req);
                        data_write_q.push_back(req);
                        rsp_write_q.push_back(req);
                        addr_read_q.push_back(req);
                        data_read_q.push_back(req);
                    end
                endcase
                if (!mas_cfg_h.pipe_drv_enb)
                    @(ev);
                seq_item_port.item_done();
            end
        join_none

        drv_behv(mas_cfg_h.pipe_drv_enb);
        //req.print();

        fork
            addr_write();
            data_write();
            rsp_write();
            addr_read();
            data_read();
        join_none

    endtask

     function void drv_behv(uvm_active_passive_enum pipe_drv_enb);
            if (pipe_drv_enb)
            begin
                `uvm_info(
                        "PIPE_DRV_ON",
                        $sformatf(
                            "pipe_drv_enb = %0d",
                            pipe_drv_enb
                        ),
                        UVM_MEDIUM
                    )
            end
            else begin
                `uvm_info(
                        "PIPE_DRV_OFF",
                        $sformatf(
                            "pipe_drv_enb = %0d",
                            pipe_drv_enb
                        ),
                        UVM_MEDIUM
                    )
            end
    endfunction

    task addr_write();
        axi_mas_seq_item #(ADDR_W,DATA_W) trans_h;
        forever begin
            wait(addr_write_q.size() != 0);
            trans_h = addr_write_q.pop_front();
            vinf.mas_drv_cb.AWID     <= trans_h.AWID;
            vinf.mas_drv_cb.AWADDR   <= trans_h.AWADDR;
            vinf.mas_drv_cb.AWLEN    <= trans_h.AWLEN;
            vinf.mas_drv_cb.AWSIZE   <= trans_h.AWSIZE;
            vinf.mas_drv_cb.AWBURST  <= trans_h.AWBURST;
            vinf.mas_drv_cb.AWLOCK   <= trans_h.AWLOCK;
            vinf.mas_drv_cb.AWCACHE  <= trans_h.AWCACHE;
            vinf.mas_drv_cb.AWPROT   <= trans_h.AWPROT;
            vinf.mas_drv_cb.AWVALID  <= 1'b1;
            @(vinf.mas_drv_cb iff
                (vinf.mas_drv_cb.AWREADY));
            `uvm_info(
                "MAS_DRV_AW_CH",
                $sformatf(
                    "[%0t] AW ID=%0h ADDR=%0h LEN=%0d SIZE=%0d BURST=%0s LOCK=%0d CACHE=%0d PROT=%0d",
                    $time,
                    trans_h.AWID,
                    trans_h.AWADDR,
                    trans_h.AWLEN,
                    trans_h.AWSIZE,
                    trans_h.AWBURST,
                    trans_h.AWLOCK,
                    trans_h.AWCACHE,
                    trans_h.AWPROT
                ),
                UVM_MEDIUM
            );
            if(addr_write_q.size() == 0)
                vinf.mas_drv_cb.AWVALID <= 1'b0;
        end
    endtask
    task data_write();
        axi_mas_seq_item #(ADDR_W,DATA_W) trans_h;
        bit wvalid_q[$];
        int wvalid_idx = 0;
        forever begin

            wait(data_write_q.size() != 0);
            trans_h = data_write_q.pop_front();
            generate_valid_q(wvalid_q,0,trans_h.WDATA.size()/2,trans_h.WDATA.size());
            wvalid_idx = 0;

            foreach(trans_h.WDATA[i]) begin

                while(wvalid_q[wvalid_idx] == 0) begin
                    vinf.mas_drv_cb.WVALID <= 0;
                    @(vinf.mas_drv_cb);
                    wvalid_idx++;
                    end

               vinf.mas_drv_cb.WID   <= trans_h.WID;
                vinf.mas_drv_cb.WDATA <= trans_h.WDATA[i];
                vinf.mas_drv_cb.WSTRB <= trans_h.WSTRB[i];
                if(i == trans_h.AWLEN)
                    vinf.mas_drv_cb.WLAST <= 1'b1;
                else
                    vinf.mas_drv_cb.WLAST <= 1'b0;
                vinf.mas_drv_cb.WVALID <= 1'b1;
                `uvm_info(
                    "MAS_DRV_W_CH",
                    $sformatf(
                        "[%0t] W ID=%0h BEAT=%0d DATA=%0h WLAST=%0d",
                        $time,
                        trans_h.WID,
                        i,
                        trans_h.WDATA[i],
                        (i == trans_h.AWLEN)
                    ),
                    UVM_MEDIUM
                );
                @(vinf.mas_drv_cb iff
                    (vinf.mas_drv_cb.WREADY));
                    wvalid_idx++;
//                vinf.mas_drv_cb.WVALID <= 1'b0;
//                vinf.mas_drv_cb.WLAST  <= 1'b0;
            end
             if(data_write_q.size() == 0) begin
                vinf.mas_drv_cb.WVALID <= 1'b0;
                vinf.mas_drv_cb.WLAST  <= 1'b0;
            end
        end
    endtask
    task rsp_write();
        axi_mas_seq_item #(ADDR_W,DATA_W) trans_h;
        axi_mas_seq_item #(ADDR_W,DATA_W) rsp;
        forever begin
            wait(rsp_write_q.size() != 0);
            trans_h = rsp_write_q.pop_front();
            vinf.mas_drv_cb.BREADY <= 1'b1;
            @(vinf.mas_drv_cb iff
                (vinf.mas_drv_cb.BVALID));
            `uvm_info(
                "MAS_DRV_B_CH",
                $sformatf(
                    "[%0t] B BID=%0h BRESP=%0h",
                    $time,
                    vinf.mas_drv_cb.BID,
                    vinf.mas_drv_cb.BRESP
                ),
                UVM_MEDIUM
            );
            $cast(
                rsp,
                trans_h.clone()
            );
            rsp.BID   = vinf.mas_drv_cb.BID;
            rsp.BRESP = vinf.mas_drv_cb.BRESP;
            rsp.set_id_info(trans_h);
            seq_item_port.put_response(rsp);
            ->ev;
        end
    endtask
    task addr_read();
        axi_mas_seq_item #(ADDR_W,DATA_W) trans_h;
        forever begin
            wait(addr_read_q.size() != 0);
            trans_h = addr_read_q.pop_front();
            vinf.mas_drv_cb.ARID     <= trans_h.ARID;
            vinf.mas_drv_cb.ARADDR   <= trans_h.ARADDR;
            vinf.mas_drv_cb.ARLEN    <= trans_h.ARLEN;
            vinf.mas_drv_cb.ARSIZE   <= trans_h.ARSIZE;
            vinf.mas_drv_cb.ARBURST  <= trans_h.ARBURST;
            vinf.mas_drv_cb.ARLOCK   <= trans_h.ARLOCK;
            vinf.mas_drv_cb.ARCACHE  <= trans_h.ARCACHE;
            vinf.mas_drv_cb.ARPROT   <= trans_h.ARPROT;
            vinf.mas_drv_cb.ARVALID  <= 1'b1;
            @(vinf.mas_drv_cb iff
                (vinf.mas_drv_cb.ARREADY));
            `uvm_info(
                "MAS_DRV_AR_CH",
                $sformatf(
                    "[%0t] AR ID=%0h ADDR=%0h LEN=%0d SIZE=%0d",
                    $time,
                    trans_h.ARID,
                    trans_h.ARADDR,
                    trans_h.ARLEN,
                    trans_h.ARSIZE
                ),
                UVM_MEDIUM
            );
            if(addr_read_q.size() == 0)
                vinf.mas_drv_cb.ARVALID <= 1'b0;
        end
    endtask
    task data_read();
        axi_mas_seq_item #(ADDR_W,DATA_W) trans_h;
        axi_mas_seq_item #(ADDR_W,DATA_W) rsp;
        int beat;
        forever begin
            wait(data_read_q.size() != 0);
            trans_h = data_read_q.pop_front();
            $cast(
                rsp,
                trans_h.clone()
            );
            rsp.RDATA = new[trans_h.ARLEN + 1];
            beat = 0;
            vinf.mas_drv_cb.RREADY <= 1'b1;
            forever begin
                @(vinf.mas_drv_cb iff
                    (vinf.mas_drv_cb.RVALID));
                rsp.RID   = vinf.mas_drv_cb.RID;
                rsp.RRESP = vinf.mas_drv_cb.RRESP;
                rsp.RDATA[beat] = vinf.mas_drv_cb.RDATA;
                `uvm_info(
                    "MAS_DRV_R_CH",
                    $sformatf(
                        "[%0t] R ID=%0h BEAT=%0d DATA=%0h RLAST=%0d RRESP=%0h",
                        $time,
                        vinf.mas_drv_cb.RID,
                        beat,
                        vinf.mas_drv_cb.RDATA,
                        vinf.mas_drv_cb.RLAST,
                        vinf.mas_drv_cb.RRESP
                    ),
                    UVM_MEDIUM
                );
                if(vinf.mas_drv_cb.RLAST) begin
                    rsp.set_id_info(trans_h);
                    seq_item_port.put_response(rsp);
                    ->ev;
                    break;
                end
                beat++;
            end
        end
    endtask

    function automatic void generate_valid_q(
        ref bit valid_q[$],
        input int unsigned min,
        input int unsigned max,
        input int unsigned total
    );

        int unsigned toggle_down;

        valid_q.delete();

        toggle_down = $urandom_range(max, min);

        if (toggle_down > (total - 1))
            toggle_down = total - 1;

        // Add random idle cycles
        repeat(toggle_down)
            valid_q.push_back(1'b0);

        // Add valid beats, reserving the final beat
        repeat(total - toggle_down -2)
            valid_q.push_back(1'b1);

        // Randomize valid and idle positions
        valid_q.shuffle();

        // First beat must always be valid
        valid_q.push_back(1'b1);

        // Final beat must always be valid
        valid_q.push_front(1'b1);

    endfunction

endclass
`endif
