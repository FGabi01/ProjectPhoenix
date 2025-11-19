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
    output logic [3:0]  id_rs_addr,
    output logic [15:0] ex_alu_result,
    output logic [3:0]  ex_rd_addr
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

    logic [3:0]  dec_rs_addr_out, dec_rd_addr_out, dec_alu_op_out;
    logic [15:0] dec_rd_data_a_out, dec_rd_data_b_out;
    logic        dec_reg_write_out, dec_alu_src_out, dec_mem_write_out;
    logic        dec_mem_read_out, dec_mem_to_reg_out;
    logic [3:0]  dec_imm4_shamt_out, dec_imm4_ldi_out, dec_shamt_ldi_out;

    decode_stage decode_stage_inst (
        .clk(clk),
        .reset(reset),
        .pc_in(id_pc),
        .instr_in(id_instr),
        .wb_reg_write(wb_reg_write),
        .wb_wr_addr(wb_wr_addr),
        .wb_wr_data(wb_wr_data),
        .dec_alu_op(dec_alu_op_out),
        .dec_alu_src(dec_alu_src_out),
        .dec_reg_write(dec_reg_write_out),
        .dec_mem_write(dec_mem_write_out),
        .dec_mem_read(dec_mem_read_out),
        .dec_mem_to_reg(dec_mem_to_reg_out),
        .dec_rd_addr(dec_rd_addr_out),
        .dec_rs_addr(dec_rs_addr_out),
        .dec_rd_data_a(dec_rd_data_a_out),
        .dec_rd_data_b(dec_rd_data_b_out),
        .dec_imm4_shamt(dec_imm4_shamt_out),
        .dec_imm4_ldi(dec_imm4_ldi_out),
        .dec_shamt_ldi(dec_shamt_ldi_out)
    );
    // Hook up decode outputs for inspection
    assign id_alu_op = dec_alu_op_out;
    assign id_reg_write = dec_reg_write_out;
    assign id_rd_addr = dec_rd_addr_out;
    assign id_rs_addr = dec_rs_addr_out;

    // --- ID/EX Register ---
    logic [15:0] ex_pc, ex_rd_data_a, ex_rd_data_b;
    logic [3:0]  ex_alu_op, ex_rd_addr, ex_rs_addr;
    logic [3:0]  ex_imm4_shamt, ex_imm4_ldi, ex_shamt_ldi;
    logic        ex_alu_src, ex_reg_write, ex_mem_write, ex_mem_read, ex_mem_to_reg;
    
    id_ex_reg id_ex_reg_inst (
        .clk(clk), .reset(reset), .stall_in(stall), .flush_in(flush),
        .pc_in(id_pc), .rd_data_a_in(dec_rd_data_a_out), .rd_data_b_in(dec_rd_data_b_out),
        .rd_addr_in(dec_rd_addr_out), .rs_addr_in(dec_rs_addr_out),
        .imm4_shamt_in(dec_imm4_shamt_out), .imm4_ldi_in(dec_imm4_ldi_out), .shamt_ldi_in(dec_shamt_ldi_out),
        .alu_op_in(dec_alu_op_out), .alu_src_in(dec_alu_src_out), .reg_write_in(dec_reg_write_out),
        .mem_write_in(dec_mem_write_out), .mem_read_in(dec_mem_read_out), .mem_to_reg_in(dec_mem_to_reg_out),
        .pc_out(ex_pc), .rd_data_a_out(ex_rd_data_a), .rd_data_b_out(ex_rd_data_b),
        .rd_addr_out(ex_rd_addr), .rs_addr_out(ex_rs_addr),
        .imm4_shamt_out(ex_imm4_shamt), .imm4_ldi_out(ex_imm4_ldi), .shamt_ldi_out(ex_shamt_ldi),
        .alu_op_out(ex_alu_op), .alu_src_out(ex_alu_src), .reg_write_out(ex_reg_write),
        .mem_write_out(ex_mem_write), .mem_read_out(ex_mem_read), .mem_to_reg_out(ex_mem_to_reg)
    );

    // --- Execute Stage ---
    logic [15:0] ex_store_data;
    logic [3:0] ex_flags;

    execute_stage execute_stage_inst (
        .pc_in(ex_pc), .rd_data_a_in(ex_rd_data_a), .rd_data_b_in(ex_rd_data_b),
        .rd_addr_in(ex_rd_addr), .imm4_shamt_in(ex_imm4_shamt), .imm4_ldi_in(ex_imm4_ldi), .shamt_ldi_in(ex_shamt_ldi),
        .alu_op_in(ex_alu_op), .alu_src_in(ex_alu_src),
        .reg_write_in(ex_reg_write), .mem_write_in(ex_mem_write), .mem_read_in(ex_mem_read), .mem_to_reg_in(ex_mem_to_reg),
        .alu_result_out(ex_alu_result), .flags_out(ex_flags), .store_data_out(ex_store_data), .rd_addr_out(ex_rd_addr),
        .reg_write_out(), .mem_write_out(), .mem_read_out(), .mem_to_reg_out()
    );

endmodule
