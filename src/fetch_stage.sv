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

    // Mock Instruction ROM to test Forwarding and Load-Use Hazard
    always_comb begin
        case (pc_current)
            16'h0000: instr_out = 16'hF114; // LDI R1, 0x1, 4  (R1 = 0x10)
            16'h0001: instr_out = 16'hF224; // LDI R2, 0x2, 4  (R2 = 0x20)
            16'h0002: instr_out = 16'h3E12; // STRAL R1, R2    (Mem[R1] = R2) -> Forwarding needed for R1, R2
            16'h0003: instr_out = 16'h2E31; // LDRAL R3, R1    (R3 = Mem[R1]) -> Forwarding needed for R1
            16'h0004: instr_out = 16'h4E33; // ADDAL R3, R3    (R3 = R3 + R3) -> Load-Use Hazard, needs STALL
            default:  instr_out = 16'h0000; // HLT
        endcase
    end
    
    // Assign PC output for pipeline register
    assign pc_out = pc_current;

endmodule
