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
    
    // Input flags for conditional execution
    input  logic [3:0]  flags_in,
    
    // Outputs to ID/EX Register
    output logic [3:0]  dec_cond,
    output logic [3:0]  dec_alu_op,
    output logic        dec_alu_src,
    output logic        dec_reg_write,
    output logic        dec_mem_write,
    output logic        dec_mem_read,
    output logic        dec_mem_to_reg,
    output logic [3:0]  dec_rd_addr,
    output logic [3:0]  dec_rs_addr,
    output logic [15:0] dec_rd_data_a,
    output logic [15:0] dec_rd_data_b,
    output logic [3:0]  dec_imm4_shamt,
    output logic [3:0]  dec_imm4_ldi,
    output logic [3:0]  dec_shamt_ldi,
    output logic        dec_illegal_op_exception,
    output logic        dec_halt_request,
	 input  logic [3:0]  dread_addr,
    output logic [15:0] dread_data
);

    logic branch; // Not used yet
    logic illegal_op_exception;

    decoder dec_inst (
        .instr(instr_in),
        .flags(flags_in), // Flags tied to 0 for now
        .alu_op(dec_alu_op),
        .alu_src(dec_alu_src),
        .reg_write(dec_reg_write),
        .mem_write(dec_mem_write),
        .mem_read(dec_mem_read),
        .mem_to_reg(dec_mem_to_reg),
        .branch(branch),
        .rd_addr(dec_rd_addr),
        .rs_addr(dec_rs_addr),
        .imm4_shamt(dec_imm4_shamt),
        .imm4_ldi(dec_imm4_ldi),
        .shamt_ldi(dec_shamt_ldi),
        .illegal_op_exception(illegal_op_exception),
        .halt_request(dec_halt_request)
    );

    assign dec_illegal_op_exception = illegal_op_exception;
    
    // Condition code is always in bits [11:8] for all instruction formats
    // that have one. For others, it doesn't matter what we extract.
    assign dec_cond = instr_in[11:8];

    reg_file reg_file_inst (
        .clk(clk),
        .reset(reset),
        .wr_addr(wb_wr_addr),
        .wr_data(wb_wr_data),
        .we(wb_reg_write),
        .rd_addr_a(dec_rs_addr),
        .rd_data_a(dec_rd_data_a),
        .rd_addr_b(dec_rd_addr),
        .rd_data_b(dec_rd_data_b),
		  .dread_addr(dread_addr),
        .dread_data(dread_data)
    );
    
endmodule
