`timescale 1ns / 1ps

module fetch_stage (
    input  logic        clk,
    input  logic        reset,
    
    // Control from later stages
    input  logic        pc_stall,
    input  logic        branch_taken,
    input  logic [15:0] branch_target_addr,
    input  logic        exception_taken,
    input  logic [15:0] exception_vector,
    
    // Memory Interface for Instruction Fetch
    input  logic [15:0] if_read_data_in,
    input  logic        if_wait_request_in,
    output logic [23:0] if_phys_addr_out,
    output logic        if_read_req_out,

    // Outputs to IF/ID register
    output logic [15:0] pc_out,
    output logic [15:0] instr_out
);
    
    logic [15:0] pc_current;
    logic [7:0] cs_reg; // Assume CS is 0 for now
    
    pc_unit pc_inst (
        .clk(clk),
        .reset(reset),
        .branch_taken(branch_taken),
        .pc_stall(pc_stall || if_wait_request_in),
        .exception_taken(exception_taken),
        .branch_target_addr(branch_target_addr),
        .exception_vector(exception_vector),
        .cs(cs_reg),
        .pc_out(pc_current),
        .physical_pc_out() // Not used yet
    );

    // Always request an instruction. The memory system will provide it when ready.
    // If the pipeline is stalled, we keep requesting the same instruction until the stall is resolved.
    assign if_read_req_out = 1'b1;
    
    // Physical address generation (simplified)
    assign if_phys_addr_out = {cs_reg, pc_current};

    // Instruction comes from the memory system
    assign instr_out = if_read_data_in;
    
    // Assign PC output for pipeline register
    assign pc_out = pc_current;

endmodule
