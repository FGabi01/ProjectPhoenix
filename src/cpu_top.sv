`timescale 1ns / 1ps

module cpu_top (
    input  logic clk,
    input  logic reset,
    
    // Outputs for testbench inspection
    output logic [15:0] if_pc,
    output logic [15:0] id_pc,
    output logic [15:0] id_instr,
    output logic [3:0]  id_alu_op,
    output logic        id_reg_write,
    output logic [3:0]  id_rd_addr,
    output logic [3:0]  id_rs_addr
);

    // Wires between stages
    logic [15:0] if_instr_out;
    
    // For now, no stall or flush logic
    logic stall = 1'b0;
    logic flush = 1'b0;
    
    // For now, no branch logic
    logic branch_taken = 1'b0;
    logic [15:0] branch_offset = 16'h0000;
    
    // For now, no writeback
    logic wb_reg_write = 1'b0;
    logic [3:0]  wb_wr_addr = 4'b0000;
    logic [15:0] wb_wr_data = 16'h0000;

    fetch_stage fetch_stage_inst (
        .clk(clk),
        .reset(reset),
        .pc_stall(stall),
        .branch_taken(branch_taken),
        .branch_offset(branch_offset),
        .pc_out(if_pc),
        .instr_out(if_instr_out)
    );

    if_id_reg if_id_reg_inst (
        .clk(clk),
        .reset(reset),
        .stall_in(stall),
        .flush_in(flush),
        .pc_in(if_pc),
        .instr_in(if_instr_out),
        .pc_out(id_pc),
        .instr_out(id_instr)
    );

    decode_stage decode_stage_inst (
        .clk(clk),
        .reset(reset),
        .pc_in(id_pc),
        .instr_in(id_instr),
        .wb_reg_write(wb_reg_write),
        .wb_wr_addr(wb_wr_addr),
        .wb_wr_data(wb_wr_data),
        .dec_alu_op(id_alu_op),
        .dec_reg_write(id_reg_write),
        .dec_rd_addr(id_rd_addr),
        .dec_rs_addr(id_rs_addr),
        .dec_rd_data_a(),
        .dec_rd_data_b()
    );

endmodule
