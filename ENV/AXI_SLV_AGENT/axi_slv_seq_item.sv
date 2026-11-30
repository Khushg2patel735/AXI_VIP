//======================================================================
// File Name      : axi_slv_seq_item.sv
// Class Name     : axi_slv_seq_item
// Project        : AXI3
// Author         : Khush Patel
// Created On     : 2026-07-20 20:37:18
// Last Modified  : 2026-11-19 17:00:29
// Language       : SystemVerilog
//
// Description    :
//   Defines the transaction-level representation of an AXI slave
//   sequence item. Contains write address, write data, write response,
//   read address, and read data information.
//
// Functionality  :
//   - Stores AXI write and read transaction attributes.
//   - Represents burst information and associated data.
//   - Provides parameterized address and data widths.
//   - Defines basic transaction constraints.
//   - Provides helper functions for WRAP burst boundary calculation.
//
// Parameters     :
//   ADDR_W        : AXI address bus width.
//   DATA_W        : AXI data bus width.
//
// Notes          :
//   - AXI3 and AXI4 have different burst-length and WID requirements.
//   - Protocol-mode-specific restrictions must be applied by the VIP.
//   - Request fields and response fields must be populated according
//     to the slave agent's transaction flow.
//
//======================================================================

`ifndef AXI_SLV_SEQ_ITEM_SV
`define AXI_SLV_SEQ_ITEM_SV

class axi_slv_seq_item #(int ADDR_W = 32,
                         int DATA_W = 32) extends uvm_sequence_item;

    //==================================================================
    // PARAMETERS AND SUPPORTING TYPES
    //==================================================================

    localparam int STRB_W = DATA_W / 8;

    // AXI burst type encoding.
    typedef enum bit [1:0] {
        FIXED = 2'b00,
        INCR  = 2'b01,
        WRAP  = 2'b10
    } BURST_TYPE;

    // Transaction operation type.
    typedef enum bit [1:0] {
        WRITE = 2'b00,
        READ  = 2'b01,
        SWR   = 2'b10
    } TRANSFER_TYPE_E;


    //==================================================================
    // TRANSACTION CONTROL
    //==================================================================

    // Transfer type selected for the transaction.
    rand TRANSFER_TYPE_E transfer_type;


    //==================================================================
    // [AW] WRITE ADDRESS CHANNEL
    //==================================================================

    // AWID [3:0]
    // Write Address ID.
    // Identifies the write transaction and is returned on BID.
    bit [3:0] AWID;

    // AWADDR [ADDR_W-1:0]
    // Write Address.
    // Specifies the starting byte address of the write burst.
    bit [ADDR_W-1:0] AWADDR;

    // AWLEN [7:0]
    // Write Burst Length.
    // Specifies the number of transfers in the burst minus one.
    bit [7:0] AWLEN;

    // AWSIZE [2:0]
    // Write Burst Size.
    // Specifies the number of bytes transferred per beat.
    bit [2:0] AWSIZE;

    // AWBURST [1:0]
    // Write Burst Type.
    // Defines FIXED, INCR, or WRAP address progression.
    BURST_TYPE AWBURST;

    // AWLOCK [1:0]
    // Write Lock Type.
    // Specifies the exclusive access attributes of the transaction.
    bit [1:0] AWLOCK;

    // AWCACHE [3:0]
    // Write Cache Attributes.
    // Provides memory attribute information for the transaction.
    bit [3:0] AWCACHE;

    // AWPROT [2:0]
    // Write Protection Attributes.
    // Specifies privilege, security, and instruction/data access.
    bit [2:0] AWPROT;


    //==================================================================
    // [W] WRITE DATA CHANNEL
    //==================================================================

    // WID [3:0]
    // Write Data ID.
    // Identifies the write transaction associated with the data beat.
    // Used in AXI3; not present in AXI4.
    bit [3:0] WID;

    // WDATA [DATA_W-1:0]
    // Write Data.
    // Each array element represents one write data beat.
    bit [DATA_W-1:0] WDATA[];

    // WSTRB [STRB_W-1:0]
    // Write Strobes.
    // Each bit identifies the validity of the corresponding byte lane.
    bit [STRB_W-1:0] WSTRB[];

    // WLAST
    // Write Last.
    // Indicates the final transfer of a write burst.
    bit WLAST;


    //==================================================================
    // [B] WRITE RESPONSE CHANNEL
    //==================================================================

    // BID [3:0]
    // Write Response ID.
    // Identifies the write transaction being responded to.
    bit [3:0] BID;

    // BRESP [1:0]
    // Write Response.
    // Indicates the completion status of the write transaction.
    bit [1:0] BRESP;


    //==================================================================
    // [AR] READ ADDRESS CHANNEL
    //==================================================================

    // ARID [3:0]
    // Read Address ID.
    // Identifies the read transaction.
    rand bit [3:0] ARID;

    // ARADDR [ADDR_W-1:0]
    // Read Address.
    // Specifies the starting byte address of the read burst.
    bit [ADDR_W-1:0] ARADDR;

    // ARLEN [7:0]
    // Read Burst Length.
    // Specifies the number of transfers in the burst minus one.
    bit [7:0] ARLEN;

    // ARSIZE [2:0]
    // Read Burst Size.
    // Specifies the number of bytes transferred per beat.
    bit [2:0] ARSIZE;

    // ARBURST [1:0]
    // Read Burst Type.
    // Defines FIXED, INCR, or WRAP address progression.
    BURST_TYPE ARBURST;

    // ARLOCK [1:0]
    // Read Lock Type.
    // Specifies the exclusive access attributes of the transaction.
    bit [1:0] ARLOCK;

    // ARCACHE [3:0]
    // Read Cache Attributes.
    // Provides memory attribute information for the transaction.
    bit [3:0] ARCACHE;

    // ARPROT [2:0]
    // Read Protection Attributes.
    // Specifies privilege, security, and instruction/data access.
    bit [2:0] ARPROT;


    //==================================================================
    // [R] READ DATA CHANNEL
    //==================================================================

    // RID [3:0]
    // Read Data ID.
    // Identifies the read transaction associated with the response.
    rand bit [3:0] RID;

    // RDATA [DATA_W-1:0]
    // Read Data.
    // Each array element represents one read data beat.
    bit [DATA_W-1:0] RDATA[];

    // RRESP [1:0]
    // Read Response.
    // Indicates the status of the corresponding read data transfer.
    bit [1:0] RRESP;

    // RLAST
    // Read Last.
    // Indicates the final transfer of a read burst.
    bit RLAST;


    //==================================================================
    // CONSTRAINTS
    //==================================================================

    // Read response ID must match the associated read address ID.
    constraint ID_SIZE {
        RID == ARID;
    }

    // Write transfer size must not exceed the configured data bus width.
    constraint AWSIZE_RESTRICT {
        (1 << AWSIZE) <= STRB_W;
    }

    // Read transfer size must not exceed the configured data bus width.
    constraint ARSIZE_RESTRICT {
        (1 << ARSIZE) <= STRB_W;
    }

    // Expected write data array size.
    constraint WDATA_SIZE_C {
        soft WDATA.size() == (AWLEN + 1);
    }

    // Expected write strobe array size.
    constraint STRB_SIZE_C {
        soft WSTRB.size() == (AWLEN + 1);
    }

    // Expected read data array size.
    constraint RDATA_SIZE_C {
        soft RDATA.size() == (ARLEN + 1);
    }


    //==================================================================
    // WRAP BURST CALCULATION FUNCTIONS
    //==================================================================

    // Function : get_total_byte_transfer
    //
    // Purpose:
    //   Calculates the total number of bytes transferred in a burst.
    //
    // Inputs:
    //   burst_size : Number of bytes per transfer is 2**burst_size.
    //   burst_len  : Burst length field (number of transfers minus one).
    //
    // Returns:
    //   Total number of bytes in the burst.
    //
    // Notes:
    //   Calculation is performed when called, so changes to the
    //   transaction attributes are reflected in the result.
    //==================================================================

    function int unsigned get_total_byte_transfer(
        input bit [2:0] burst_size,
        input bit [7:0] burst_len
    );
        return (1 << burst_size) * (burst_len + 1);
    endfunction


    // Function : get_lower_wrap_boundary
    //
    // Purpose:
    //   Calculates the lower address boundary of a WRAP burst.
    //
    // Inputs:
    //   start_addr : Starting address of the burst.
    //   total_bytes: Total number of bytes in the burst.
    //
    // Returns:
    //   Lower WRAP boundary address.
    //==================================================================

    function bit [ADDR_W-1:0] get_lower_wrap_boundary(
        input bit [ADDR_W-1:0] start_addr,
        input int unsigned total_bytes
    );

        if (total_bytes == 0)
            return '0;

        return (start_addr / total_bytes) * total_bytes;

    endfunction


    // Function : get_upper_wrap_boundary
    //
    // Purpose:
    //   Calculates the upper address boundary of a WRAP burst.
    //
    // Inputs:
    //   lower_boundary : Lower WRAP boundary address.
    //   total_bytes    : Total number of bytes in the burst.
    //
    // Returns:
    //   Upper WRAP boundary address.
    //==================================================================

    function bit [ADDR_W-1:0] get_upper_wrap_boundary(
        input bit [ADDR_W-1:0] lower_boundary,
        input int unsigned total_bytes
    );

        return lower_boundary + total_bytes;

    endfunction


    //==================================================================
    // UVM FACTORY REGISTRATION AND AUTOMATION
    //==================================================================

    `uvm_object_param_utils_begin(axi_slv_seq_item#(ADDR_W,DATA_W))

        `uvm_field_enum(TRANSFER_TYPE_E, transfer_type, UVM_ALL_ON)

        `uvm_field_int(AWID,    UVM_ALL_ON)
        `uvm_field_int(AWADDR,  UVM_ALL_ON)
        `uvm_field_int(AWLEN,   UVM_ALL_ON)
        `uvm_field_int(AWSIZE,  UVM_ALL_ON)
        `uvm_field_enum(BURST_TYPE, AWBURST, UVM_ALL_ON)
        `uvm_field_int(AWLOCK,  UVM_ALL_ON)
        `uvm_field_int(AWCACHE, UVM_ALL_ON)
        `uvm_field_int(AWPROT,  UVM_ALL_ON)

        `uvm_field_int(WID,     UVM_ALL_ON)
        `uvm_field_array_int(WDATA, UVM_ALL_ON)
        `uvm_field_array_int(WSTRB, UVM_ALL_ON)
        `uvm_field_int(WLAST,   UVM_ALL_ON)

        `uvm_field_int(BID,     UVM_ALL_ON)
        `uvm_field_int(BRESP,   UVM_ALL_ON)

        `uvm_field_int(ARID,    UVM_ALL_ON)
        `uvm_field_int(ARADDR,  UVM_ALL_ON)
        `uvm_field_int(ARLEN,   UVM_ALL_ON)
        `uvm_field_int(ARSIZE,  UVM_ALL_ON)
        `uvm_field_enum(BURST_TYPE, ARBURST, UVM_ALL_ON)
        `uvm_field_int(ARLOCK,  UVM_ALL_ON)
        `uvm_field_int(ARCACHE, UVM_ALL_ON)
        `uvm_field_int(ARPROT,  UVM_ALL_ON)

        `uvm_field_int(RID,     UVM_ALL_ON)
        `uvm_field_array_int(RDATA, UVM_ALL_ON)
        `uvm_field_int(RRESP,   UVM_ALL_ON)
        `uvm_field_int(RLAST,   UVM_ALL_ON)

    `uvm_object_utils_end


    //==================================================================
    // CONSTRUCTOR
    //==================================================================
    function new(string name = "axi_slv_seq_item");
        super.new(name);
    endfunction

endclass

`endif

