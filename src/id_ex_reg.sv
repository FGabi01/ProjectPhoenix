`timescale 1ns / 1ps

module id_ex_reg (
    input  logic        clk,
    input  logic        reset,
    input  logic        stall_in,
    input  logic        flush_in,

    // Control Signals In
    input  logic [3:0]  cond_in,
    input  logic [3:0]  alu_op_in,
    input  logic        alu_src_in,
    input  logic        reg_write_in,
    input  logic        mem_write_in,
    input  logic        mem_read_in,
    input  logic        mem_to_reg_in,

    // Data In
    input  logic [15:0] pc_in,
    input  logic [15:0] rd_data_a_in,
    input  logic [15:0] rd_data_b_in,
    input  logic [3:0]  rd_addr_in,
    input  logic [3:0]  rs_addr_in,
    input  logic [3:0]  imm4_shamt_in,
    input  logic [3:0]  imm4_ldi_in,
    input  logic [3:0]  shamt_ldi_in,
	 
	 input  logic [1:0]  forward_a_cmd_in,
    input  logic [1:0]  forward_b_cmd_in,

    // Control Signals Out
    output logic [3:0]  cond_out,
    output logic [3:0]  alu_op_out,
    output logic        alu_src_out,
    output logic        reg_write_out,
    output logic        mem_write_out,
    output logic        mem_read_out,
    output logic        mem_to_reg_out,

    // Data Out
    output logic [15:0] pc_out,
    output logic [15:0] rd_data_a_out,
    output logic [15:0] rd_data_b_out,
    output logic [3:0]  rd_addr_out,
    output logic [3:0]  rs_addr_out,
    output logic [3:0]  imm4_shamt_out,
    output logic [3:0]  imm4_ldi_out,
    output logic [3:0]  shamt_ldi_out,
	 
	 output logic [1:0]  forward_a_cmd_out,
    output logic [1:0]  forward_b_cmd_out
);

   always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            cond_out       <= 4'b1110; // Default to AL (Always)
            alu_op_out     <= 4'b0000;
            alu_src_out    <= 1'b0;
            reg_write_out  <= 1'b0;
            mem_write_out  <= 1'b0;
            mem_read_out   <= 1'b0;
            mem_to_reg_out <= 1'b0;
            
            pc_out         <= 16'b0;
            rd_data_a_out  <= 16'b0;
            rd_data_b_out  <= 16'b0;
            rd_addr_out    <= 4'b0;
            rs_addr_out    <= 4'b0;
            imm4_shamt_out <= 4'b0;
            imm4_ldi_out   <= 4'b0;
            shamt_ldi_out  <= 4'b0;
            forward_a_cmd_out <= 2'b00;
            forward_b_cmd_out <= 2'b00;
        end else if (flush_in) begin
            cond_out       <= 4'b1110; // AL
            alu_op_out     <= 4'b0000;
            alu_src_out    <= 1'b0;
            reg_write_out  <= 1'b0;
            mem_write_out  <= 1'b0;
            mem_read_out   <= 1'b0;
            mem_to_reg_out <= 1'b0;
            rd_addr_out    <= 4'b0000; // Zero out Rd on flush
            forward_a_cmd_out <= 2'b00;
            forward_b_cmd_out <= 2'b00;
        end else if (!stall_in) begin
            cond_out       <= cond_in;
            alu_op_out     <= alu_op_in;
            alu_src_out    <= alu_src_in;
            reg_write_out  <= reg_write_in;
            mem_write_out  <= mem_write_in;
            mem_read_out   <= mem_read_in;
            mem_to_reg_out <= mem_to_reg_in;
            forward_a_cmd_out <= forward_a_cmd_in;
            forward_b_cmd_out <= forward_b_cmd_in;
            pc_out         <= pc_in;
            rd_data_a_out  <= rd_data_a_in;
            rd_data_b_out  <= rd_data_b_in;
            rd_addr_out    <= rd_addr_in;
            rs_addr_out    <= rs_addr_in;
            imm4_shamt_out <= imm4_shamt_in;
            imm4_ldi_out   <= imm4_ldi_in;
            shamt_ldi_out  <= shamt_ldi_in;
        end
    end
endmodule
