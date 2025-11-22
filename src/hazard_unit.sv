`timescale 1ns / 1ps

module hazard_unit (
    // Inputs from ID/EX register
    input  logic [3:0]  id_ex_rd_addr,
    input  logic        id_ex_reg_write,

    // Inputs from EX/MEM register
    input  logic [3:0]  ex_mem_rd_addr,
    input  logic        ex_mem_reg_write,
    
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

    logic ex_hazard, mem_hazard, data_hazard;
    logic alu_busy;

    // Logic to detect if ALU is still processing (Multi-cycle op)
    assign alu_busy = ~alu_done;

    // A data hazard occurs when an instruction in Decode wants to read a register
    // that a preceding instruction in Execute or Memory stage is going to write to.
    
    // Check dependency on instruction in EX stage.
    logic rs_match_ex, rd_match_ex;
    assign rs_match_ex = (id_ex_rd_addr == dec_rs_addr) && (dec_rs_addr != 4'b0000);
    assign rd_match_ex = (id_ex_rd_addr == dec_rd_addr) && (dec_rd_addr != 4'b0000);
    assign ex_hazard = id_ex_reg_write && (rs_match_ex || rd_match_ex);

    // Check dependency on instruction in MEM stage.
    logic rs_match_mem, rd_match_mem;
    assign rs_match_mem = (ex_mem_rd_addr == dec_rs_addr) && (dec_rs_addr != 4'b0000);
    assign rd_match_mem = (ex_mem_rd_addr == dec_rd_addr) && (dec_rd_addr != 4'b0000);
    assign mem_hazard = ex_mem_reg_write && (rs_match_mem || rd_match_mem);

    assign data_hazard = ex_hazard || mem_hazard;
    
    // --- Control Logic ---

    // 1. PC Stall: Stop fetching if we have a Hazard OR the ALU is busy.
    assign pc_stall    = (data_hazard || alu_busy) && !illegal_op_exception;

    // 2. IF/ID Stall: Hold the current decode instruction if Hazard OR ALU busy.
    assign if_id_stall = (data_hazard || alu_busy) && !illegal_op_exception;

    // 3. ID/EX Stall:
    // If the ALU is busy, we MUST stall the ID/EX register to keep the 
    // MUL/DIV operands stable for the extra cycles.
    assign id_ex_stall = alu_busy;

    // 4. Flushes:
    // We flush ID/EX for data hazards to insert a bubble into the pipeline.
    // We DO NOT flush for ALU busy (we want the instruction to finish!).
    assign id_ex_flush = data_hazard || illegal_op_exception;
    assign if_id_flush = illegal_op_exception;

endmodule
