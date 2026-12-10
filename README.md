# IDVS AXI VIP — Project Architecture Summary

> Scope: static source review of the existing AXI_VIP tree. No compilation or simulation was run; runtime behavior and protocol compliance remain unverified unless stated otherwise.

## 1. Project overview

This UVM testbench connects a master and a slave agent at pin level in AXI_VIP/TOP/tb_top.sv. The test flow is axi_sanity_test → axi_main_vseqs → axi_main_seqs → master sequencer/driver. The slave is reactive through observation: axi_slv_monitor samples master AW/AR/W handshakes and publishes objects through analysis ports into FIFOs on axi_slv_sequencer. axi_slv_base_seqs consumes those FIFOs, updates associative-array memory, and submits B/R response items to the slave driver.

Burst logic appears in master item constraints and strobe generation, master W beat iteration and WLAST, slave monitor beat sampling, slave memory address stepping for FIXED/INCR/WRAP, and slave RLAST generation. This is not yet a complete verified burst path: slave AW/W/AR driver tasks are empty, master monitor is a stub, response capture is incomplete, and W beat packing in the slave monitor duplicates the WLAST beat.

## 2. Directory structure

~~~mermaid
flowchart TD
  ROOT[IDVS_AXI_VIP] --> ENV[AXI_VIP/ENV]
  ENV --> M[AXI_MASTER_AGENT]
  ENV --> S[AXI_SLAVE_AGENT]
  ENV --> ENVF[axi_env.sv and packages]
  ROOT --> TEST[AXI_VIP/TEST]
  TEST --> CB[Callbacks]
  ROOT --> TOP[AXI_VIP/TOP/tb_top.sv]
  ROOT --> SIM[AXI_VIP/SIM]
  SIM --> MK[Makefile]
  SIM --> WAVE[wave.do]
~~~

| Group | Contents and purpose |
|---|---|
| ENV/AXI_MASTER_AGENT | Master config, sequence item, driver, callback base, sequencer, monitor, agent, interface, package. |
| ENV/AXI_SLAVE_AGENT | Slave config/item/driver/callback/sequencer/monitor/agent/interface/package and reactive axi_slv_base_seqs. |
| ENV | Width macros, environment package/environment, virtual sequencer. |
| TEST | Master base/main sequences, virtual sequences, base/sanity tests, slave helper, test package. |
| TEST/Callbacks | Callback package and master/slave signal-toggle overrides. |
| TOP | Clock, reset, interfaces, pin wiring, VIF setup and run_test. |
| SIM | Questa-oriented Makefile and wave.do. |

## 3. Overall UVM architecture

axi_env creates axi_mas_agent, axi_slv_agent, and virtual_seqr. The virtual sequencer holds handles to both agent sequencers. Active agents create sequencer and driver; both agents create monitors. Their drivers connect seq_item_port to sequencer export. Only the slave agent connects monitor analysis ports to sequencer FIFOs. No scoreboard is instantiated.

~~~mermaid
flowchart TD
  T[axi_sanity_test] --> E[axi_env]
  E --> MA[mas_agt_h: axi_mas_agent]
  E --> SA[slv_agt_h: axi_slv_agent]
  E --> VS[vir_seqr: virtual_seqr]
  VS -. mas_seqr_h .-> MS[axi_mas_sequencer]
  VS -. slv_seqr_h .-> SS[axi_slv_sequencer]
  MA --> MD[axi_mas_driver]
  MA --> MM[axi_mas_monitor stub]
  MA --> MS
  SA --> SD[axi_slv_driver]
  SA --> SM[axi_slv_monitor]
  SA --> SS
  SM -->|analysis ports| SS
  SS -->|analysis FIFOs| SB[axi_slv_base_seqs]
  SB -->|responses| SD
  MD <-->|AXI pins| TOP[tb_top]
  SD <-->|AXI pins| TOP
~~~

Master sequence-item flow and the observed slave response flow are separate paths:

~~~mermaid
flowchart LR
  SEQ[axi_main_seqs] -->|start_item/finish_item| SQ[axi_mas_sequencer]
  SQ -->|seq_item_export| DRV[axi_mas_driver.fetch_packet]
  DRV -->|channel tasks| IF[master interface]
  IF --> TOP[tb_top wiring]
~~~

~~~mermaid
flowchart LR
  TOP[tb_top pins] --> MON[axi_slv_monitor]
  MON -->|analysis port| EXP[axi_slv_sequencer analysis export]
  EXP --> FIFO[slv_aw/ar/w_analysis_fifo]
  FIFO --> SEQ[axi_slv_base_seqs]
  SEQ -->|start_item/finish_item response| SQ[axi_slv_sequencer]
  SQ -->|seq_item_export| DRV[axi_slv_driver.fetch_packet]
  DRV -->|B or R response task| TOP
~~~

## 4. Master UVC explanation

axi_mas_agent.sv gets mas_config and mas_intf, conditionally creates mas_seqr_h/mas_drv_h, always creates mas_mon_h, and connects the driver's pull port to the sequencer. It copies pipeline, outstanding, wait-limit, and axi3_active settings into the driver. axi_mas_sequencer is a thin parameterized uvm_sequencer.

axi_mas_config fields include is_active, axi3_active, pip_drv_enb, out_of_order_enb, write/read_outstand_enb, write/read_max_wait, handshake_enb, ready_wait_for_valid, rready_valid_latency, bready_valid_latency, and string-keyed sig_cfg. set_sig_toggle only works when handshake_enb is true. Defaults for AWVALID/ARVALID/WVALID/BREADY/RREADY are continue_high. out_of_order_enb is declared/printed but not used in the inspected master driver.

axi_mas_monitor.run_phase is empty; it has no VIF or analysis port and does not observe transactions. Master fetch_packet queues an item for address/data work and calls item_done before the pin transaction completes. No completed response item is returned to its sequence.

## 5. Slave UVC explanation

axi_slv_agent.sv obtains slv_config and slv_intf, conditionally creates active sequencer/driver, always creates monitor, connects the pull port, assigns VIF/config, and connects the monitor AW/AR/W/packed-W ports to four analysis FIFOs on axi_slv_sequencer.

The reactive base sequence consumes AW FIFO for writes, AR FIFO for reads, and W FIFO once per expected beat. The packed-W FIFO is connected but not consumed by axi_slv_base_seqs. axi_slv_config has analogous toggle settings and get_ready_wait_for_valid. In axi_sanity_test, ready_wait_for_valid is assigned to mas_config twice; slv_config.get_ready_wait_for_valid remains default zero.

axi_slv_base_seqs.body forks read_data and write_data. Monitor observations arrive through FIFOs. mem_write reads W beats and updates MEM, then enqueues a B response; mem_read creates an R data item. The slave driver's fetch_packet classifies items as B responses when BID !== 'x, otherwise as read data. Driver drive forks response/data tasks and toggle dispatchers.

Important omissions: axi_slv_driver.write_addr_channel, write_data_channel and read_addr_channel are empty. READY for these channels is driven by dispatchers. In axi_slv_monitor.w_channel_sample each beat is pushed to wdata_q, and a WLAST beat is pushed a second time. The packing task waits for AW queue count to equal W queue count, so duplicate observations can misalign or strand transactions. WLAST is not copied into sampled W items.

## 6. Transaction classes and fields

### Master axi_mas_seq_item

Defined in ENV/AXI_MASTER_AGENT/axi_mas_seq_item.sv, with defaults ADDR/DATA/ID/USER widths 32/32/2/1. type_e is WRITE, READ, or SIM_WR; AWBURST enum FIXED/INCR/WRAP has values 0/1/2; ARBURST is 2 bits.

| Channel | Fields |
|---|---|
| AW | AWID, AWADDR, AWLEN, AWSIZE, AWBURST, AWLOCK, AWCACHE, AWPROT, AWREGION, AWQOS, AWUSER |
| W | WDATA[\$], WSTRB[\$], WUSER, WID; no item WLAST |
| B | BRESP, BID, BUSER, non-random |
| AR | ARID, ARADDR, ARLEN, ARSIZE, ARBURST, ARLOCK, ARCACHE, ARPROT, ARREGION, ARQOS, ARUSER |
| R | RID, scalar RDATA, RRESP, RUSER, non-random; no item RLAST |

Constraints set WDATA/WSTRB queue size to AWLEN+1, disallow reserved burst code, limit AxSIZE to bus width, restrict WRAP lengths to 2/4/8/16 beats and FIXED lengths to 1–16 beats, and constrain INCR address span to a 4KB page. Only WRAP is constrained to AxSIZE alignment. post_randomize builds WSTRB from AWADDR offset and AWSIZE; unaligned/narrow lane behavior needs checking.

### Slave axi_slv_seq_item

Defined in ENV/AXI_SLAVE_AGENT/axi_slv_seq_item.sv. It contains AW/AR controls, W and R data queues, response IDs and codes. WLAST is scalar, but the monitor does not assign it. WSTRB elements are DATA_WIDTH bits rather than DATA_WIDTH/8 bits. There are no constraints or burst sizing automation.

## 7. Driver and monitor operation

Master run_phase calls initial_reset, starts fetch_packet, then drive. Fetch queues WRITE/SIM_WR to waddr_q and wdata_q, READ/SIM_WR to raddr_q, and calls item_done. drive forks AW, W, B observation, AR, R observation and five VALID/READY dispatchers. AW and W task loops are independent. In non-pipelined mode AW waits for wdata_burst_done; pipeline mode skips that wait. Outstanding counts increment/decrement at address and response handshakes.

write_addr_channel waits for queue/outstanding room, raises aw_req_pending, waits for aw_valid_ev, calls drive_waddr_signals, waits for AWREADY and lowers AWVALID. write_data_channel iterates WDATA, raises w_req_pending, waits for w_valid_ev, asserts WLAST at index AWLEN, drives WDATA/WSTRB, waits for WREADY, then clears WVALID/WLAST. Address fields are assigned after the VALID event, which deserves a race review. The read address task has the same event-then-drive structure. Response tasks update flags/counters only; they do not copy response fields into the master item.

Slave monitor forks AW, AR, W sampling and write packing. It samples VALID/READY edges, but has no B or R monitor. AWREGION/QOS/USER are conditionally copied based on axi3_active; ARQOS and ARUSER are omitted. Sampling tasks are launched with join_none.

## 8. Sequencer and sequence operation

axi_main_seqs.body creates an item, calls start_item, randomizes in axi_normal_transfer, and calls finish_item. Inline constraints map the virtual sequence values into the item; item constraints determine remaining values and post_randomize generates strobes.

axi_main_vseqs.body creates axi_main_seqs, copies selected values, then starts it on p_sequencer.mas_seqr_h. axi_base_vseqs.body contains only a commented-out slave sequence start in a fork. The sanity test instead starts the reactive slave sequence in base-test run_phase.

axi_slv_base_seqs response items use start_item/finish_item. Writes set BRESP=2'b01 and BID=AWID. Reads set RID=ARID, populate RDATA queue, then set BID='x to mark it as read data. RRESP is not explicitly assigned meaningful response data.

## 9. Environment and virtual sequencer

Hierarchy paths include uvm_test_top.env_h.mas_agt_h.{mas_seqr_h,mas_drv_h,mas_mon_h}, uvm_test_top.env_h.slv_agt_h.{slv_seqr_h,slv_drv_h,slv_mon_h}, and uvm_test_top.env_h.vir_seqr. axi_env.connect_phase directly assigns both sequencer handles to vir_seqr. These are handles for sequence coordination, not TLM connections.

## 10. Configuration propagation

tb_top sets master/slave virtual interfaces in uvm_config_db at env_h.mas_agt_h and env_h.slv_agt_h paths. axi_sanity_test creates configs in its parent build_phase, configures them, then publishes them to env_h.mas_agt_h / env_h.slv_agt_h. Agents retrieve config and VIF in build_phase; driver gets config/VIF from agent connect_phase. Slave monitor receives config/VIF there. defines.svh sets widths 32/32/2/1.

## 11. Callback mechanism

Both drivers register callback bases with uvm_register_cb and call pre_toggle_cb(this,target_sig) in dispatch_sig_toggle before consulting sig_cfg. Derived callbacks update the driver's config table. Supported modes are continue_high, random_toggle, toggle_with_range, high_for_beats. Slave READY applies to AW/W/AR; master VALID applies to AW/W/AR, and master READY to B/R.

Master ready_wait_for_valid can wait for BVALID/RVALID; bready_valid_latency and rready_valid_latency add cycles. Slave get_ready_wait_for_valid supports -1=random, 0=no wait, 1=wait for peer VALID. The sanity test attaches callbacks after ten initial writes and #500. It sets master handshake_enb=0, so the master dispatcher ignores selected toggle modes and callbacks do not achieve the requested patterns. Slave handshake_enb=1, allowing its callback overrides to affect the dispatcher. set_sig_toggle is ignored when handshake_enb is false.

No START_DELAY or named gap callback API was found. Pipeline/outstanding switches exist but no gap-specific mechanism was identified. high_for_beats relies on completion flags; W/B/R completion flags are set, but AW/AR completion flags are not set in inspected paths, so those modes may not terminate.

## 12. Complete AXI write flow

1. tb_top calls run_test("axi_sanity_test").
2. axi_sanity_test.run_phase raises an objection, calls super.run_phase, then creates and starts randomized write virtual sequences.
3. axi_main_vseqs copies AW/data fields into axi_main_seqs and starts it on vir_seqr.mas_seqr_h.
4. axi_main_seqs creates/randomizes axi_mas_seq_item and finishes it.
5. Master fetch_packet receives the item, queues it for AW and W, calls item_done.
6. Concurrent AW and W tasks drive their channels. AW waits for AWREADY; W drives each queue beat and WLAST at AWLEN.
7. tb_top connects master AW/W pins to slave interface.
8. Slave monitor captures handshakes and writes analysis records. axi_slv_base_seqs consumes AW and W FIFOs, processing AWLEN+1 beats.
9. mem_write selects FIXED/INCR/WRAP memory update, then write_response submits BRESP=01/BID=AWID.
10. Slave driver drives BVALID/BRESP/BID and waits for BREADY.
11. Master sees BVALID && BREADY and decrements count/sets flag. Response is not copied to the master sequence item; no master monitor publishes it.

The sanity test constrains FIXED AWLEN to the range 15–25, while axi_base_vseqs also constrains FIXED length to 0–15. Their intersection is only AWLEN=15, so the test does not exercise the requested longer fixed bursts.

~~~mermaid
sequenceDiagram
  participant T as axi_sanity_test
  participant V as axi_main_vseqs
  participant Q as axi_main_seqs
  participant MS as axi_mas_sequencer
  participant MD as axi_mas_driver
  participant BUS as tb_top
  participant MON as axi_slv_monitor
  participant SS as axi_slv_sequencer FIFOs
  participant S as axi_slv_base_seqs
  participant SD as axi_slv_driver
  T->>V: start virtual sequence
  V->>Q: start master sequence
  Q->>MS: start_item/randomize/finish_item
  MS->>MD: get_next_item; queue AW/W; item_done
  par AW channel
    MD->>BUS: AWVALID and AW controls
    BUS-->>MD: AWREADY handshake
    BUS-->>MON: AW handshake
  and W channel
    MD->>BUS: WVALID, WDATA, WSTRB, WLAST per beat
    BUS-->>MD: WREADY per beat
    BUS-->>MON: W handshake per beat
  end
  MON->>SS: publish AW/W observations
  SS->>S: get AW; get each W beat
  S->>S: update memory by burst helper
  S->>SD: enqueue B response
  SD->>BUS: BVALID, BRESP, BID
  BUS-->>MD: BVALID and BREADY
~~~

AW and W execute in independent forked tasks. Non-pipelined mode waits for W burst completion after AW handshake; pipelined mode does not. The slave memory path processes expected beat count but does not validate WLAST against AWLEN.

## 13. Complete AXI read flow

1. Test starts a READ virtual sequence; it maps AR fields into axi_main_seqs.
2. Master item is randomized and queued; sequence item completes before pin-level response.
3. read_addr_channel drives AR controls and waits for ARREADY.
4. Slave monitor samples AR handshake and publishes to slv_ar_analysis_fifo.
5. axi_slv_base_seqs.mem_read selects a burst helper, sets RID from ARID, and builds RDATA queue; BID='x marks the item as read data.
6. Slave driver loops from zero through ARLEN, drives RDATA/RID and RLAST at final index, waiting for RREADY each beat.
7. Master read_data_channel only observes final RVALID && RREADY && RLAST and decrements outstanding count. It has no request-ID keyed response storage. Slave RID=ARID is the only explicit response association.
8. RRESP is not initialized meaningfully by the sequence. tb_top wires RRESP to the master, but does not wire slave RID or RUSER to master. The top also assigns slave ARLOCK from master AWLOCK, and omits several user/QOS sideband connections; the interface declarations use different master/slave user widths.

~~~mermaid
sequenceDiagram
  participant T as axi_sanity_test
  participant V as axi_main_vseqs
  participant Q as axi_main_seqs
  participant MD as axi_mas_driver
  participant BUS as tb_top
  participant MON as axi_slv_monitor
  participant SS as slv_ar_analysis_fifo
  participant S as axi_slv_base_seqs
  participant SD as axi_slv_driver
  T->>V: start virtual sequence
  V->>Q: start master sequence
  Q->>MD: AR item via sequencer
  MD->>BUS: ARVALID + AR controls
  BUS-->>MD: ARREADY handshake
  BUS-->>MON: AR handshake
  MON->>SS: analysis write
  SS->>S: read_data gets request
  S->>S: mem_read builds RDATA queue
  S->>SD: enqueue RID=ARID response
  loop each beat through ARLEN
    SD->>BUS: RVALID/RDATA/RID; RLAST on final beat
    BUS-->>SD: RREADY handshake
  end
  BUS-->>MD: final R handshake
~~~

## 14. Simulation and Makefile guide

SIM/Makefile derives UVM_HOME from QUESTA_HOME, adds include directories and compiles interfaces, slave package, master package, environment, callback and test packages, and top using vlog with coverage. Targets: comp, sim, sim_g, gui, run_all, merge, cov, report, delete. sim runs vsim -vopt tb_top -c -do "run -all;exit". Coverage recipes name abc.ucdb, $(T_name).ucdb, merged.ucdb and covhtmlreport/index.html. wave.do lists master interface signals. The Makefile T_name/default All_case values do not align clearly with tb_top's hardcoded axi_sanity_test, so test selection through those targets is unverified. Tool-default transcript/log behavior is not specified. No simulation/compile was run.

SRC order: interfaces, axi_slv_pkg, axi_mas_pkg, axi_env_pkg, callback package, test package, top. axi_env_pkg imports master/slave packages before including virtual sequencer/environment. Makefile includes ../TB despite no such source directory in the inventory.

~~~mermaid
flowchart LR
  MI[master interface] --> SP[axi_slv_pkg]
  SI[slave interface] --> SP
  MI --> MP[axi_mas_pkg]
  SP --> EP[axi_env_pkg]
  MP --> EP
  EP --> CP[axi_callback_pkg]
  MP --> CP
  SP --> CP
  CP --> TP[axi_test_pkg]
  EP --> TP
  MP --> TP
  SP --> TP
  TP --> TOP[tb_top]
~~~

This diagram summarizes package imports and the Makefile source ordering; it does not imply RTL modules beyond the two interface files.

## 15. AXI3/AXI4 hybrid protocol behavior

protocol_type_e {AXI3, AXI, AXI_LITE, AXI_STREAM} appears in axi_mas_base_seqs.sv, but no active selector using it was found. Effective switch name axi3_active is a uvm_active_passive_enum, not a protocol enum. Master drives WID when driver axi3_active is UVM_ACTIVE, WUSER as X in that mode; AW/AR region/QOS/user fields are driven when config axi3_active is UVM_PASSIVE. Slave read path likewise drives RUSER X when axi3_active is active. Sequence item axi3_active is carried but driver decisions use config/member copies. This mapping is inconsistent and does not prove AXI3/AXI4 compatibility. Base sequence has an AXI3-style read INCR length limit 0–15 when active and 0–255 otherwise, but master item constraints do not vary by this switch. No verified ID ordering model, mode-specific WID association, or AXI3-specific restrictions are established.

## 16. Existing Burst implementation

Master item represents AW/AR address, LEN, SIZE, BURST, ID; WDATA/WSTRB are per-beat queues. There is no per-beat address list. Master sends one address and loops data entries. Constraints implement queue length, size bound, WRAP lengths/alignment and INCR 4KB span; FIXED max is 16 beats. post_randomize produces WSTRB.

Master write_data_channel sends each beat, WSTRB, and WLAST at AWLEN; slave monitor samples beats; slave sequence has FIXED/INCR/WRAP memory functions. INCR advances to next AxSIZE boundary. WRAP computes total bytes, lower/upper bounds, increments, and wraps. Read helpers mirror address policy; slave driver makes RLAST from ARLEN.

~~~mermaid
flowchart LR
  SQ[axi_main_seqs item WDATA/WSTRB queues] --> FETCH[axi_mas_driver.fetch_packet]
  FETCH --> WQ[wdata_q]
  WQ --> WDRV[write_data_channel]
  WDRV -->|one W handshake per queue entry; WLAST at AWLEN| PINS[tb_top W channel]
  PINS --> MON[axi_slv_monitor.w_channel_sample]
  MON --> WFIFO[slv_w_analysis_fifo]
  AW[AW handshake sample] --> AWFIFO[slv_aw_analysis_fifo]
  AWFIFO --> MEMSEQ[axi_slv_base_seqs.mem_write]
  WFIFO --> MEMSEQ
  MEMSEQ --> MEM[MEM byte associative array]
  AR[AR handshake sample] --> ARFIFO[slv_ar_analysis_fifo]
  ARFIFO --> READ[axi_slv_base_seqs.mem_read]
  READ --> RQ[rdata_q]
  RQ --> RDRV[axi_slv_driver.read_data_channel]
  RDRV -->|RDATA beats; RLAST at ARLEN| RPINS[tb_top R channel]
~~~

Memory helpers process all bus byte lanes regardless of AxSIZE, while stepping by 2**AxSIZE. Narrow/unaligned byte lane semantics are incomplete. WLAST does not terminate or validate memory processing; expected count comes from AWLEN. Master response values are not associated into the originating item. At protocol level AxLEN means beats-minus-one, AxSIZE is log2(bytes/beat), WRAP has legal lengths/alignment, INCR must not cross 4KB, and VALID must persist until handshake. Source partially encodes these rules but no assertions or runtime protocol checks were executed. Alignment is constrained only for WRAP. Reset recovery, IDs, and stall corner cases need verification.

## 17. Burst feature implementation status matrix

Status meanings: Fully implemented, Partially implemented, Not implemented, Implemented but requires verification, Cannot be verified from available source.

| Feature | Current implementation | Source evidence | Status | Missing work / concerns |
|---|---|---|---|---|
| AW/AR burst fields | Address, length, size, burst, IDs are represented and driven. | axi_mas_seq_item.sv; axi_mas_driver.sv drive_waddr_signals/drive_raddr_signals | Fully implemented | Handshake/race and mode behavior still require verification. |
| W beats and WSTRB | Queues constrained to AWLEN+1; strobes generated post_randomize. | axi_mas_seq_item.sv DATA_SIZE_C, STRB_SIZE_C, post_randomize | Partially implemented | Check unaligned/narrow byte lanes. |
| Multi-beat master W | Iterates WDATA and drives data/strobe per beat. | axi_mas_driver.sv write_data_channel | Implemented but requires verification | Verify stalls, event ordering and item lifetime. |
| WLAST | Asserted when index equals AWLEN. | axi_mas_driver.sv write_data_channel | Implemented but requires verification | No independent item consistency check. |
| Master read capture | Final R handshake decrements outstanding count. | axi_mas_driver.sv read_data_channel | Partially implemented | No RDATA/RRESP/ID capture or response association. |
| Slave multi-beat R | Loops ARLEN+1, drives RID/RDATA and final RLAST. | axi_slv_driver.sv read_data_channel/drive_rdata_signals | Partially implemented | Response arrays/wires and RRESP need validation. |
| FIXED | Memory helper repeats address. | axi_slv_base_seqs.sv fixed_write/fixed_read | Partially implemented | Byte lanes use entire bus, not transfer-size lanes. |
| INCR | Helper advances to next 2**AxSIZE boundary. | axi_slv_base_seqs.sv incr_write/incr_read | Partially implemented | Narrow/unaligned lanes need work and verification. |
| WRAP | Computes region and wraps after upper bound. | axi_slv_base_seqs.sv wrap_write/wrap_read | Implemented but requires verification | Whole-bus lane processing and boundary corners untested. |
| LEN/SIZE legality | Size limit, WRAP/FIXED lengths, INCR 4KB constraints exist. | axi_mas_seq_item.sv constraints | Partially implemented | No alignment except WRAP; write INCR length and mode limits need review. |
| WRAP restrictions | Legal encoded lengths and transfer-size alignment. | axi_mas_seq_item.sv WWRAP_C/RWRAP_C/WRAP_ALIGN_C | Fully implemented | Validate widths and boundary math. |
| INCR 4KB | Low 12-bit address plus span constrained <=4096. | axi_mas_seq_item.sv BOUNDARY_4KB_C | Implemented but requires verification | Check arithmetic width and exact boundary cases. |
| READY/VALID stalls | Dispatchers have random/range/high-for-beats modes and wait handshakes. | Both driver dispatch_sig_toggle methods | Partially implemented | Master handshake_enb=0 in sanity; AW/AR completion flags appear unset. |
| Independent AW/W | Master forks AW and W channel tasks. | axi_mas_driver.sv drive | Fully implemented | Timing and outstanding behavior need directed tests. |
| Slave AW/W/AR driver work | Three named tasks have empty bodies. | axi_slv_driver.sv write_addr_channel/write_data_channel/read_addr_channel | Not implemented | Reactive work currently comes from monitor FIFOs; clarify expected driver architecture. |
| Slave W burst packing | Samples each W handshake, duplicates WLAST sample in queue. | axi_slv_monitor.sv w_channel_sample/write_addr_data_packing | Partially implemented | Can misalign queues; does not copy WLAST. |
| Response IDs/codes | B sets BID=AWID, BRESP=01; read sets RID=ARID. | axi_slv_base_seqs.sv write_response/read helpers | Partially implemented | RRESP and master response capture/top wiring incomplete. |
| AXI3/AXI4 selection | enum switch exists; protocol enum unused. | configs, axi_mas_base_seqs.sv, drivers | Cannot be verified from available source | axi3_active semantics and signal conditions conflict. |
| Reset mid-burst | Drivers reset outputs; slave deletes response queues. | driver initial_reset/reset_signals methods | Implemented but requires verification | In-flight FIFO/sequence/counter recovery not shown comprehensively. |

## 18. Burst development roadmap

| Stage | Study / current state | Likely files | Verification and completion criteria |
|---|---|---|---|
| 1. Item contract | Master constraints/strobes exist; slave item width/automation differs. | Master/slave seq items, master base/vseq | Document WRITE/READ/SIM_WR fields and legal lengths/sizes; resolve conflicting constraints before coding. |
| 2. One-beat baseline | Master AW/W loops exist; slave monitor sees requests; slave channel tasks are empty. | Both drivers, slave monitor, base sequence, top | Check one request observed once, one matching response, clean completion. |
| 3. Multi-beat INCR | Master loops WDATA; slave memory increments addresses. | Master driver, slave monitor, base sequence | Test AWLEN 0/1/max, strobes, page boundary, stalls on first/mid/final beat, one WLAST; verify exactly AWLEN+1 data. |
| 4. FIXED/WRAP | Slave helpers exist; master WRAP constraints exist. | Item constraints, base sequence, memory | Cover allowed WRAP lengths, region boundaries, FIXED repeated address, narrow sizes. Match a reference byte-address calculation. |
| 5. Observability/responses | Master monitor is empty; slave W packing duplicates final beat; master responses are not returned. | Monitors, sequencer, response path, top | Ensure one coherent observed transaction and check response ID/code/data/last. |
| 6. Protocol mode/IDs | axi3_active ambiguous; out_of_order unused; no ID-based response association. | Configs, drivers, sequences | Define AXI3/AXI4 contract, test mode length/WID, multiple IDs and ordering. |
| 7. Stress/reset | Output reset exists but in-flight handling is partial. | Drivers, top, tests | Backpressure all channels, simultaneous traffic, max outstanding, reset mid-burst and recovery; no deadlock or stale beats. |

No source modifications are proposed. This staged roadmap preserves the current architecture.

## 19. Important files to study first

1. ENV/AXI_MASTER_AGENT/axi_mas_seq_item.sv — fields, constraints, WSTRB.
2. TEST/axi_main_seqs.sv and TEST/axi_main_vseqs.sv — data mapping to item/sequencer.
3. ENV/AXI_MASTER_AGENT/axi_mas_driver.sv — channels, WLAST, response counters, stalls.
4. ENV/AXI_SLAVE_AGENT/axi_slv_monitor.sv and axi_slv_sequencer.sv — capture/FIFO path.
5. ENV/AXI_SLAVE_AGENT/axi_slv_base_seqs.sv — memory model and burst address progression.
6. ENV/AXI_SLAVE_AGENT/axi_slv_driver.sv — response driving, dispatchers, empty channel tasks.
7. TEST/axi_sanity_test.sv — constraints, test config and callbacks.
8. TOP/tb_top.sv — pin wiring, omitted/mismatched wires.
9. SIM/Makefile — build/run recipe; not executed for this review.

## 20. Technical glossary

| Term | Meaning here |
|---|---|
| UVC | UVM verification component group; master and slave agents. |
| Sequence item | Transaction object passed sequence → sequencer → driver. |
| Sequencer | Pull endpoint for items; slave sequencer also owns analysis FIFOs. |
| Driver | Converts items to pins or drives slave response pins. |
| Monitor | Samples handshakes; only slave monitor has active sampling logic. |
| Virtual sequence/sequencer | Coordinates agent activity using sequencer handles. |
| Analysis port/FIFO | Monitor-to-consumer broadcast transport, used for slave request observation. |
| VALID/READY | Transfer occurs on a clock edge where both are high. |
| AxLEN | Beats minus one; actual count is AxLEN+1. |
| AxSIZE | Log2(bytes per beat). |
| FIXED/INCR/WRAP | Repeated, incrementing, or wrap-region address progression. |
| WSTRB | Byte-lane write enables. |
| WLAST/RLAST | Final write/read beat markers. |
| Outstanding | Accepted address without completed response/final read beat. |
| Callback | Driver hook; these callbacks update signal-toggle configuration. |
| VIF | Virtual interface handle used by class-based components. |
| axi3_active | UVM active/passive enum repurposed as protocol switch; semantics unclear. |

---

## Inspection and confidence notes

The root AGENTS.md and source under AXI_VIP/ENV, AXI_VIP/TEST, AXI_VIP/TOP, and AXI_VIP/SIM were inspected. Driver, monitor, sequence, test, top wiring and Makefile conclusions were cross-checked against source. Claims describe static implementation only; compilation, runtime, waveforms, coverage, and protocol compliance were not checked. No existing source file was modified.
