`timescale 1ns / 1ps

module hazard_unit (
    // Inputs from ID/EX register
    input  logic        id_ex_mem_read,
    input  logic [3:0]  id_ex_rd_addr,
    input  logic        id_ex_reg_write,
    
    // NEW: Input from ALU (Execute Stage)
    input  logic        alu_done, 

    // Inputs from Decode Stage (current instruction's register addresses)
    input  logic [3:0]  dec_rs_addr,
    input  logic [3:0]  dec_rd_addr,
    input  logic        illegal_op_exception,

    // Outputs to control pipeline
    output logic        pc_stall,
    output logic        if_id_stall,
    output logic        id_ex_stall, // NEW: Required to hold the MUL/DIV op in EX
    output logic        if_id_flush,
    output logic        id_ex_flush  // To insert a NOP
);

    logic load_use_hazard;
    logic alu_hazard;
    logic rs_match, rd_match;
    logic alu_busy;

    // Logic to detect if ALU is still processing (Multi-cycle op)
    // If alu_done is 0, we are busy.
    assign alu_busy = ~alu_done;

    // A load-use hazard occurs when an instruction in the Decode stage wants to read
    // a register that the instruction in the Execute stage is currently loading from memory.
    
    // Check if the destination register of the LDR instruction in EX stage
    // matches either of the source registers for the instruction in ID stage.
    assign rs_match = (id_ex_rd_addr == dec_rs_addr) && (dec_rs_addr != 4'b0000);
    assign rd_match = (id_ex_rd_addr == dec_rd_addr) && (dec_rd_addr != 4'b0000);

    // This is a conservative check; some instructions don't read Rd. But it's safe.
    assign load_use_hazard = id_ex_mem_read && (rs_match || rd_match);
    
    // An ALU hazard occurs if the instruction in EX writes to a register (that isn't a load)
    // which is used as a source by the instruction in ID.
    assign alu_hazard = id_ex_reg_write && !id_ex_mem_read && (rs_match || rd_match);
    
    // --- Control Logic ---

    // 1. PC Stall: Stop fetching if we have a Hazard OR the ALU is busy.
    assign pc_stall    = (load_use_hazard || alu_hazard || alu_busy) && !illegal_op_exception;

    // 2. IF/ID Stall: Hold the current decode instruction if Hazard OR ALU busy.
    assign if_id_stall = (load_use_hazard || alu_hazard || alu_busy) && !illegal_op_exception;

    // 3. ID/EX Stall (NEW): 
    // If the ALU is busy, we MUST stall the ID/EX register to keep the 
    // MUL/DIV operands stable for the extra cycles.
    // (Load-Use does NOT stall ID/EX; it flushes it to insert a bubble).
    assign id_ex_stall = alu_busy;

    // 4. Flushes:
    // We flush ID/EX for data hazards to insert a bubble.
    // We DO NOT flush for ALU busy (we want the instruction to finish!).
    assign id_ex_flush = (load_use_hazard || alu_hazard) || illegal_op_exception;
    assign if_id_flush = illegal_op_exception;

endmodule
