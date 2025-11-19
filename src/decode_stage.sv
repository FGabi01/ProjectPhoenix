`timescale 1ns / 1ps

module decode_stage (
    input  logic        clk,
    input  logic        reset,
    
    // Inputs from IF/ID register
    input  logic [15:0] pc_in,
    input  logic [15:0] instr_in,

    // Inputs from Writeback stage (for reg file)
    input  logic        wb_reg_write,
    input  logic [3:0]  wb_wr_addr,
    input  logic [15:0] wb_wr_data,
    
    // Outputs for verification in testbench
    output logic [3:0]  dec_alu_op,
    output logic        dec_reg_write,
    output logic [3:0]  dec_rd_addr,
    output logic [3:0]  dec_rs_addr,
    output logic [15:0] dec_rd_data_a,
    output logic [15:0] dec_rd_data_b
);

    logic [3:0]  rs_addr;
    logic [3:0]  rd_addr;

    decoder dec_inst (
        .instr(instr_in),
        .flags(4'b0000), // Flags tied to 0 for now
        .alu_op(dec_alu_op),
        .alu_src(),
        .reg_write(dec_reg_write),
        .mem_write(),
        .mem_read(),
        .mem_to_reg(),
        .branch(),
        .rd_addr(rd_addr),
        .rs_addr(rs_addr),
        .imm4_shamt(),
        .imm4_ldi(),
        .shamt_ldi()
    );

    reg_file reg_file_inst (
        .clk(clk),
        .reset(reset),
        .wr_addr(wb_wr_addr),
        .wr_data(wb_wr_data),
        .we(wb_reg_write),
        .rd_addr_a(rs_addr), // Typically Rs is port A
        .rd_data_a(dec_rd_data_a),
        .rd_addr_b(rd_addr), // Typically Rd is port B
        .rd_data_b(dec_rd_data_b)
    );
    
    assign dec_rd_addr = rd_addr;
    assign dec_rs_addr = rs_addr;

endmodule
