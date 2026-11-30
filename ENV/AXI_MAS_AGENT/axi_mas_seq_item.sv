//======================================================================
// File Name      : axi_mas_seq_item.sv
// Module Name    : axi_mas_seq_item
// Project        : AXI3
// Author         : Khush Patel
// Created On     : 2026-07-20 20:37:18
// Last Modified  : 2026-11-20 10:21:05
// Language       : SystemVerilog
//
// Description    : AXI3 master transaction sequence item.
//                  Represents write and read burst transactions.
//======================================================================
`ifndef AXI_MAS_SEQ_ITEM_SV
`define AXI_MAS_SEQ_ITEM_SV

class axi_mas_seq_item #(int ADDR_W = 32,
                         int DATA_W = 32) extends uvm_sequence_item;

//======================================================================
// Supporting Types
//======================================================================

    // AXI3 burst type encoding.
    //
    // FIXED : Address remains constant for every transfer.
    // INCR  : Address increments by the transfer size.
    // WRAP  : Address increments and wraps at the burst boundary.
    //
    // 2'b11 is reserved by the AXI3 protocol.

    typedef enum bit [1:0] {
        FIXED = 2'b00,
        INCR  = 2'b01,
        WRAP  = 2'b10
    } BURST_TYPE_E;


    // Transaction type used internally by the VIP.
    //
    // WRITE : Write transaction.
    // READ  : Read transaction.
    // SWR   : Internal VIP-defined transaction type.
    //
    // Note: These are not AXI protocol signal encodings.

    typedef enum {
        WRITE,
        READ,
        SWR
    } TRANSFER_TYPE_E;


    // Internal transaction control.
    //
    // transfer_type : Selects the transaction operation.
    // sparse_mode   : Enables sparse write-data generation.
    // sparse_pattern: Byte-lane pattern used for sparse WSTRB generation.

    rand TRANSFER_TYPE_E transfer_type;
    rand bit             sparse_mode;
    rand bit [DATA_W/8-1:0] sparse_pattern;


//======================================================================
// [AW] WRITE ADDRESS CHANNEL
//======================================================================

    // AWID [3:0]
    // Write Address ID.
    // Identifies the write transaction.
    // The same transaction ID is used to associate the corresponding
    // write data and write response.
    rand bit [3:0] AWID;


    // AWADDR [ADDR_W-1:0]
    // Write Address.
    // Specifies the starting byte address of the write burst.
    // The address of subsequent transfers is determined by AWBURST
    // and AWSIZE.
    rand bit [ADDR_W-1:0] AWADDR;


    // AWLEN [3:0]
    // Write Burst Length.
    // Specifies the number of data transfers in the write burst minus 1.
    //
    // Encoding:
    // 4'b0000 :  1 transfer
    // 4'b0001 :  2 transfers
    // 4'b0010 :  3 transfers
    // 4'b1111 : 16 transfers
    //
    // AXI3 supports a maximum burst length of 16 transfers.
    rand bit [3:0] AWLEN;


    // AWSIZE [2:0]
    // Write Burst Size.
    // Specifies the maximum number of bytes transferred in each
    // write data beat.
    //
    // Encoding:
    // 3'b000 :  1 byte
    // 3'b001 :  2 bytes
    // 3'b010 :  4 bytes
    // 3'b011 :  8 bytes
    // 3'b100 : 16 bytes
    // 3'b101 : 32 bytes
    // 3'b110 : 64 bytes
    // 3'b111 : 128 bytes
    //
    // The transfer size must not exceed the data bus width.
    rand bit [2:0] AWSIZE;


    // AWBURST [1:0]
    // Write Burst Type.
    // Defines the address calculation method for successive
    // transfers within the write burst.
    //
    // 2'b00 : FIXED - Address remains unchanged.
    // 2'b01 : INCR  - Address increments after each transfer.
    // 2'b10 : WRAP  - Address wraps at the calculated boundary.
    // 2'b11 : Reserved.
    rand BURST_TYPE_E AWBURST;


    // AWLOCK [1:0]
    // Write Lock Type.
    // Specifies the atomic access characteristics of the transaction.
    //
    // 2'b00 : Normal access.
    // 2'b01 : Exclusive access.
    // 2'b10 : Locked access.
    // 2'b11 : Reserved.
    rand bit [1:0] AWLOCK;


    // AWCACHE [3:0]
    // Write Cacheability and Bufferability Attributes.
    // Indicates the memory attributes and required transaction
    // behavior within the system.
    //
    // The interpretation of the attribute depends on the AXI3
    // memory-type encoding and the write transaction.
    rand bit [3:0] AWCACHE;


    // AWPROT [2:0]
    // Write Protection Attributes.
    //
    // AWPROT[0]:
    // 0 : Unprivileged access.
    // 1 : Privileged access.
    //
    // AWPROT[1]:
    // 0 : Secure access.
    // 1 : Non-secure access.
    //
    // AWPROT[2]:
    // 0 : Data access.
    // 1 : Instruction access.
    rand bit [2:0] AWPROT;


//======================================================================
// [W] WRITE DATA CHANNEL
//======================================================================

    // WID [3:0]
    // Write Data ID.
    // Identifies the write data transaction.
    // Used to associate write data beats with their corresponding
    // write address transaction.
    // Supports write data interleaving between different transaction IDs.
    rand bit [3:0] WID;


    // WDATA [DATA_W-1:0]
    // Write Data.
    // Carries the actual write payload from the master to the slave.
    // Each dynamic-array element represents one write data beat.
    // Expected array size = AWLEN + 1.
    rand bit [DATA_W-1:0] WDATA[];


    // WSTRB [DATA_W/8-1:0]
    // Write Strobes.
    // Qualifies individual byte lanes of the write data bus.
    //
    // 1 : Corresponding byte lane contains valid write data.
    // 0 : Corresponding byte lane is not written.
    //
    // Each strobe bit corresponds to 8 bits of WDATA.
    // Each array element represents one write data beat.
    rand bit [DATA_W/8-1:0] WSTRB[];


    // WLAST
    // Write Last.
    // Indicates the final write data transfer of a burst.
    // Asserted during the final write data beat.
    // Normally generated by the driver using the current beat index.
    bit WLAST;


//======================================================================
// [B] WRITE RESPONSE CHANNEL
//======================================================================

    // BID [3:0]
    // Write Response ID.
    // Identifies the write transaction for which the response is returned.
    // Must match the ID of the corresponding write transaction.
    bit [3:0] BID;


    // BRESP [1:0]
    // Write Response.
    // Indicates the completion status of the entire write transaction.
    //
    // 2'b00 : OKAY   - Normal access success.
    // 2'b01 : EXOKAY - Exclusive access success.
    // 2'b10 : SLVERR - Slave error.
    // 2'b11 : DECERR - Decode error.
    //
    // A single BRESP is returned for the entire write burst.
    bit [1:0] BRESP;


//======================================================================
// [AR] READ ADDRESS CHANNEL
//======================================================================

    // ARID [3:0]
    // Read Address ID.
    // Identifies the read transaction.
    // The ID is returned by the slave on the read data channel.
    rand bit [3:0] ARID;


    // ARADDR [ADDR_W-1:0]
    // Read Address.
    // Specifies the starting byte address of the read burst.
    // Subsequent transfer addresses are calculated using ARBURST
    // and ARSIZE.
    rand bit [ADDR_W-1:0] ARADDR;


    // ARLEN [3:0]
    // Read Burst Length.
    // Specifies the number of data transfers in the read burst minus 1.
    //
    // Encoding:
    // 4'b0000 :  1 transfer
    // 4'b0001 :  2 transfers
    // 4'b0010 :  3 transfers
    // 4'b1111 : 16 transfers
    //
    // AXI3 supports a maximum burst length of 16 transfers.
    rand bit [3:0] ARLEN;


    // ARSIZE [2:0]
    // Read Burst Size.
    // Specifies the maximum number of bytes transferred in each
    // read data beat.
    //
    // Number of bytes per transfer = 2 ** ARSIZE.
    // The transfer size must not exceed the data bus width.
    rand bit [2:0] ARSIZE;


    // ARBURST [1:0]
    // Read Burst Type.
    // Defines the address calculation method for successive
    // transfers within the read burst.
    //
    // 2'b00 : FIXED - Address remains unchanged.
    // 2'b01 : INCR  - Address increments after each transfer.
    // 2'b10 : WRAP  - Address wraps at the calculated boundary.
    // 2'b11 : Reserved.
    rand BURST_TYPE_E ARBURST;


    // ARLOCK [1:0]
    // Read Lock Type.
    // Specifies the atomic access characteristics of the transaction.
    //
    // 2'b00 : Normal access.
    // 2'b01 : Exclusive access.
    // 2'b10 : Locked access.
    // 2'b11 : Reserved.
    rand bit [1:0] ARLOCK;


    // ARCACHE [3:0]
    // Read Cacheability and Bufferability Attributes.
    // Indicates the memory attributes and required transaction
    // behavior within the system.
    //
    // The interpretation of the attribute depends on the AXI3
    // memory-type encoding and the read transaction.
    rand bit [3:0] ARCACHE;


    // ARPROT [2:0]
    // Read Protection Attributes.
    //
    // ARPROT[0]:
    // 0 : Unprivileged access.
    // 1 : Privileged access.
    //
    // ARPROT[1]:
    // 0 : Secure access.
    // 1 : Non-secure access.
    //
    // ARPROT[2]:
    // 0 : Data access.
    // 1 : Instruction access.
    rand bit [2:0] ARPROT;


//======================================================================
// [R] READ DATA CHANNEL
//======================================================================

    // RID [3:0]
    // Read Data ID.
    // Identifies the read transaction associated with the returned
    // read data.
    // Must correspond to the ID of the original read address transaction.
    bit [3:0] RID;


    // RDATA [DATA_W-1:0]
    // Read Data.
    // Carries the read payload returned by the slave to the master.
    // Each dynamic-array element represents one read data beat.
    // Expected array size = ARLEN + 1.
    bit [DATA_W-1:0] RDATA[];


    // RRESP [1:0]
    // Read Response.
    // Indicates the status of an individual read data transfer.
    //
    // 2'b00 : OKAY   - Normal access success.
    // 2'b01 : EXOKAY - Exclusive access success.
    // 2'b10 : SLVERR - Slave error.
    // 2'b11 : DECERR - Decode error.
    //
    // AXI3 permits a different response for each read data beat.
    bit [1:0] RRESP;


    // RLAST
    // Read Last.
    // Indicates the final read data transfer of a burst.
    // Asserted by the slave during the final read data beat.
    // Normally checked by the monitor using the expected beat index.
    bit RLAST;


//======================================================================
// CONSTRAINTS
//======================================================================

    // Transfer size must not exceed the configured data bus width.
    constraint AWSIZE_RESTRICT {
        (1 << AWSIZE) <= (DATA_W / 8);
    }

    constraint ARSIZE_RESTRICT {
        (1 << ARSIZE) <= (DATA_W / 8);
    }


    // AXI3 burst length is limited to 1-16 transfers.
    // Four-bit AWLEN and ARLEN already enforce this limit.
    constraint WID_AIX3 {solve AWID before WID;
                    WID == AWID;
                   }

    // Write data and strobe arrays must contain one element per beat.
    constraint WRITE_DATA_SIZE_C {
        WDATA.size() == (AWLEN + 1);
        WSTRB.size() == (AWLEN + 1);
    }


    // WRAP bursts support only 2, 4, 8 or 16 transfers.
    // The start address must be aligned to the transfer size.
    constraint AW_WRAP_LEGAL_C {
        if (AWBURST == WRAP) {
            AWLEN inside {4'd1, 4'd3, 4'd7, 4'd15};
            AWADDR % (1 << AWSIZE) == 0;
        }
    }

    constraint AR_WRAP_LEGAL_C {
        if (ARBURST == WRAP) {
            ARLEN inside {4'd1, 4'd3, 4'd7, 4'd15};
            ARADDR % (1 << ARSIZE) == 0;
        }
    }


//======================================================================
// UVM FACTORY REGISTRATION AND AUTOMATION
//======================================================================

    `uvm_object_param_utils_begin(axi_mas_seq_item#(ADDR_W,DATA_W))

        `uvm_field_enum(TRANSFER_TYPE_E, transfer_type, UVM_ALL_ON)
        `uvm_field_int(sparse_mode, UVM_ALL_ON)
        `uvm_field_int(sparse_pattern, UVM_ALL_ON)

        `uvm_field_int(AWID, UVM_ALL_ON)
        `uvm_field_int(AWADDR, UVM_ALL_ON)
        `uvm_field_int(AWLEN, UVM_ALL_ON)
        `uvm_field_int(AWSIZE, UVM_ALL_ON)
        `uvm_field_enum(BURST_TYPE_E, AWBURST, UVM_ALL_ON)
        `uvm_field_int(AWLOCK, UVM_ALL_ON)
        `uvm_field_int(AWCACHE, UVM_ALL_ON)
        `uvm_field_int(AWPROT, UVM_ALL_ON)

        `uvm_field_int(WID, UVM_ALL_ON)
        `uvm_field_array_int(WDATA, UVM_ALL_ON)
        `uvm_field_array_int(WSTRB, UVM_ALL_ON)
        `uvm_field_int(WLAST, UVM_ALL_ON)

        `uvm_field_int(BID, UVM_ALL_ON)
        `uvm_field_int(BRESP, UVM_ALL_ON)

        `uvm_field_int(ARID, UVM_ALL_ON)
        `uvm_field_int(ARADDR, UVM_ALL_ON)
        `uvm_field_int(ARLEN, UVM_ALL_ON)
        `uvm_field_int(ARSIZE, UVM_ALL_ON)
        `uvm_field_enum(BURST_TYPE_E, ARBURST, UVM_ALL_ON)
        `uvm_field_int(ARLOCK, UVM_ALL_ON)
        `uvm_field_int(ARCACHE, UVM_ALL_ON)
        `uvm_field_int(ARPROT, UVM_ALL_ON)

        `uvm_field_int(RID, UVM_ALL_ON)
        `uvm_field_array_int(RDATA, UVM_ALL_ON)
        `uvm_field_int(RRESP, UVM_ALL_ON)
        `uvm_field_int(RLAST, UVM_ALL_ON)

    `uvm_object_utils_end


//======================================================================
// CONSTRUCTOR
//======================================================================

    function new(string name = "axi_mas_seq_item");
        super.new(name);
    endfunction

//===============================================================
// Post-Randomization Callback
//
// Purpose:
//   Automatically generates the write strobe information after
//   successful randomization of the sequence item.
//
// Description:
//   WSTRB is a derived transaction field calculated using the
//   randomized write address, burst type, transfer size, and
//   burst length.
//
//   calc_wstrb() generates the byte-enable mask for every beat
//   of the write transaction.
//
// Note:
//   WSTRB is internally generated and should not be independently
//   randomized.
//===============================================================

function void post_randomize();
    calc_wstrb();
endfunction


//===============================================================
// Function : calc_wstrb
//
// Purpose:
//   Calculates the AXI3 write strobe (WSTRB) for every beat of
//   a write burst.
//
// Description:
//   Generates the byte-lane enable mask according to the AXI3
//   write address and burst attributes.
//
//   The calculation considers:
//
//     AWSIZE  : Number of bytes transferred per beat.
//     AWLEN   : Number of transfers in the burst minus one.
//     AWBURST : FIXED, INCR, or WRAP burst addressing.
//     AWADDR  : Starting byte address of the write transaction.
//
//   For each beat, the function:
//
//     1. Determines the valid byte-address range.
//     2. Maps byte addresses to the corresponding bus lanes.
//     3. Generates the WSTRB mask.
//     4. Applies sparse_pattern when sparse_mode is enabled.
//     5. Updates the beat address according to the burst type.
//
// Output:
//   WSTRB[] : Dynamic array containing the byte-enable mask
//             for each write data beat.
//
// Note:
//   Generated strobes must never enable byte lanes outside
//   the valid byte-address range of the corresponding transfer.
//===============================================================

function void calc_wstrb();

    int bus_bytes;
    int bytes_per_transfer;
    int beat_count;
    int lane;

    longint unsigned start_addr;
    longint unsigned aligned_addr;
    longint unsigned beat_addr;
    longint unsigned first_byte;
    longint unsigned last_byte;
    longint unsigned next_addr;
    longint unsigned wrap_size;
    longint unsigned wrap_boundary;
    longint unsigned addr;

    bit [DATA_W/8-1:0] strb;

    // Calculate transaction parameters.
    bus_bytes          = DATA_W / 8;
    bytes_per_transfer = 1 << AWSIZE;
    beat_count         = int'(AWLEN) + 1;
    start_addr         = AWADDR;
    beat_addr          = start_addr;

    // Clear previously generated strobe information.
    WSTRB.delete();

    //-----------------------------------------------------------
    // Validate bus width and transfer size.
    //-----------------------------------------------------------

    if ((DATA_W % 8) != 0 ||
        bus_bytes == 0 ||
        ((bus_bytes & (bus_bytes - 1)) != 0) ||
        bytes_per_transfer > bus_bytes) begin

        `uvm_error("WSTRB_CALC",
                   "Invalid DATA_W or AWSIZE configuration")
        return;
    end

    //-----------------------------------------------------------
    // Validate burst type.
    //-----------------------------------------------------------

    if (AWBURST == 2'b11) begin
        `uvm_error("WSTRB_CALC",
                   "Reserved AWBURST encoding is not supported")
        return;
    end

    //-----------------------------------------------------------
    // Validate AXI3 WRAP burst requirements.
    //-----------------------------------------------------------

    if (AWBURST == WRAP) begin

        if ((beat_count != 2)  &&
            (beat_count != 4)  &&
            (beat_count != 8)  &&
            (beat_count != 16)) begin

            `uvm_error("WSTRB_CALC",
                       "Invalid AXI3 WRAP burst length")
            return;
        end

        if ((start_addr % bytes_per_transfer) != 0) begin
            `uvm_error("WSTRB_CALC",
                       "AXI3 WRAP address must be aligned to transfer size")
            return;
        end

        wrap_size     = bytes_per_transfer * beat_count;
        wrap_boundary = (start_addr / wrap_size) * wrap_size;

    end
    else begin
        wrap_size     = 0;
        wrap_boundary = 0;
    end

    //-----------------------------------------------------------
    // Allocate WSTRB for all write data beats.
    //-----------------------------------------------------------

    WSTRB = new[beat_count];

    //-----------------------------------------------------------
    // Generate byte-enable strobes for every write data beat.
    //-----------------------------------------------------------

    for (int beat = 0; beat < beat_count; beat++) begin

        // Calculate the transfer-size-aligned address.
        aligned_addr =
            beat_addr - (beat_addr % bytes_per_transfer);

        first_byte = beat_addr;

        // Determine the valid byte-address range.
        if (beat_addr != aligned_addr)
            last_byte =
                aligned_addr + bytes_per_transfer - 1;
        else
            last_byte =
                beat_addr + bytes_per_transfer - 1;

        // Initialize the strobe mask.
        strb = '0;

        //-------------------------------------------------------
        // Map byte addresses to corresponding bus byte lanes.
        //-------------------------------------------------------

        for (addr = first_byte;
             addr <= last_byte;
             addr++) begin

            lane = addr % bus_bytes;
            strb[lane] = 1'b1;

        end

        //-------------------------------------------------------
        // Apply sparse byte-enable pattern when enabled.
        //-------------------------------------------------------

        if (sparse_mode)
            strb = strb & sparse_pattern;

        // Store the generated strobe for the current beat.
        WSTRB[beat] = strb;

        //-------------------------------------------------------
        // Update the address for the next write data beat.
        //-------------------------------------------------------

        case (AWBURST)

            2'b00: begin
                // FIXED: Reuse the same address for every beat.
                beat_addr = start_addr;
            end

            2'b01: begin
                // INCR: Increment by transfer size.
                if (beat == 0)
                    beat_addr =
                        aligned_addr + bytes_per_transfer;
                else
                    beat_addr =
                        beat_addr + bytes_per_transfer;
            end

            2'b10: begin
                // WRAP: Increment and wrap at the boundary.
                next_addr =
                    beat_addr + bytes_per_transfer;

                if (next_addr >=
                    wrap_boundary + wrap_size)
                    beat_addr = wrap_boundary;
                else
                    beat_addr = next_addr;
            end

        endcase

    end

endfunction

endclass
`endif
