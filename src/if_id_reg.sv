`timescale 1ns / 1ps

module if_id_reg (
    input  logic        clk,
    input  logic        reset,
    input  logic        stall_in,
    input  logic        flush_in,

    input  logic [15:0] pc_in,
    input  logic [15:0] instr_in,

    output logic [15:0] pc_out,
    output logic [15:0] instr_out
);

    localparam NOP = 16'h0000; // HLT instruction as NOP

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            pc_out <= 16'h0000;
            instr_out <= NOP;
        end else if (flush_in) begin
            pc_out <= pc_in; // PC might be needed for debug, but instr is flushed
            instr_out <= NOP;
        end else if (!stall_in) begin
            pc_out <= pc_in;
            instr_out <= instr_in;
        end
    end

endmodule
