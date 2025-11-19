`timescale 1ns / 1ps

module fetch_stage (
    input  logic        clk,
    input  logic        reset,
    
    // Control from later stages (tied off for now)
    input  logic        pc_stall,
    input  logic        branch_taken,
    input  logic [15:0] branch_offset,
    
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
        .pc_stall(pc_stall),
        .branch_offset(branch_offset),
        .cs(cs_reg),
        .pc_out(pc_current),
        .physical_pc_out() // Not used yet
    );

    // Mock Instruction ROM
    // Includes NOPs to avoid data hazards in this simple pipeline
    localparam NOP = 16'h0000; // HLT instruction
    always_comb begin
        case (pc_current)
            16'h0000: instr_out = 16'hF1A0; // LDI R1, 0xA, 0
            16'h0001: instr_out = NOP;
            16'h0002: instr_out = NOP;
            16'h0003: instr_out = NOP;
            16'h0004: instr_out = 16'hF2B0; // LDI R2, 0xB, 0
            16'h0005: instr_out = NOP;
            16'h0006: instr_out = NOP;
            16'h0007: instr_out = NOP;
            16'h0008: instr_out = 16'h4E12; // ADDAL R1, R2
            default:  instr_out = NOP;
        endcase
    end
    
    // Assign PC output for pipeline register
    assign pc_out = pc_current;

endmodule
