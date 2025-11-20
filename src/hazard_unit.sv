`timescale 1ns / 1ps

module hazard_unit (
    // Inputs from ID/EX register
    input  logic        id_ex_mem_read,
    input  logic [3:0]  id_ex_rd_addr,

    // Inputs from Decode Stage (current instruction's register addresses)
    input  logic [3:0]  dec_rs_addr,
    input  logic [3:0]  dec_rd_addr,
    input  logic        illegal_op_exception,

    // Outputs to control pipeline
    output logic        pc_stall,
    output logic        if_id_stall,
    output logic        if_id_flush,
    output logic        id_ex_flush // To insert a NOP
);

    logic load_use_hazard;
    logic rs_match, rd_match;

    // A load-use hazard occurs when an instruction in the Decode stage wants to read
    // a register that the instruction in the Execute stage is currently loading from memory.
    
    // Check if the destination register of the LDR instruction in EX stage
    // matches either of the source registers for the instruction in ID stage.
    assign rs_match = (id_ex_rd_addr == dec_rs_addr) && (dec_rs_addr != 4'b0000);
    assign rd_match = (id_ex_rd_addr == dec_rd_addr) && (dec_rd_addr != 4'b0000);

    // This is a conservative check; some instructions don't read Rd. But it's safe.
    assign load_use_hazard = id_ex_mem_read && (rs_match || rd_match);
    
    // When a hazard is detected:
    // 1. Stall the Program Counter to stop fetching new instructions.
    // 2. Stall the IF/ID register to hold the current instruction.
    // 3. Flush the ID/EX register to insert a NOP (bubble) into the pipeline.
    assign pc_stall    = load_use_hazard && !illegal_op_exception;
    assign if_id_stall = load_use_hazard && !illegal_op_exception;
    assign id_ex_flush = load_use_hazard || illegal_op_exception;
    assign if_id_flush = illegal_op_exception;

endmodule
