`timescale 1ns / 1ps

module execute_stage (
    input  logic clk,
	 input  logic reset,
    input  logic [3:0]  flags_from_mem_in,

    // Inputs from ID/EX register
    input  logic [15:0] pc_in,
    input  logic [15:0] rd_data_a_in,
    input  logic [15:0] rd_data_b_in,
    input  logic [3:0]  imm4_shamt_in,
    input  logic [3:0]  imm4_ldi_in,
    input  logic [3:0]  shamt_ldi_in,

    // Control Signals from ID/EX
    input  logic [3:0]  cond_in,
    input  logic [3:0]  alu_op_in,
    input  logic        alu_src_in,
    input  logic        reg_write_in,
    input  logic        mem_write_in,
    input  logic        mem_read_in,
    input  logic        mem_to_reg_in,

    // NEW: Forwarding Inputs
    input  logic [1:0]  forward_a_sel_in,
    input  logic [1:0]  forward_b_sel_in,
    input  logic [15:0] ex_mem_fwd_data_in,
    input  logic [15:0] mem_wb_fwd_data_in,

    // Outputs to EX/MEM register
    output logic [15:0] alu_result_out,
    output logic [3:0]  flags_out,
    output logic [15:0] store_data_out,
    
    // Control signal pass-through
    output logic        reg_write_out,
    output logic        mem_write_out,
    output logic        mem_read_out,
    output logic        mem_to_reg_out,

    // Branch control
    output logic        branch_taken_out,
    output logic [15:0] branch_target_out,
	 output logic alu_done
);

    logic [15:0] alu_a_operand;
    logic [15:0] alu_b_operand;
    logic [15:0] ldi_immediate;
    logic [15:0] alu_b_reg_operand;

    // Combinatorial barrel shifter for LDI immediate
    always_comb begin
        case(shamt_ldi_in)
            4'd0:  ldi_immediate = {12'h0, imm4_ldi_in};
            4'd4:  ldi_immediate = {8'h0, imm4_ldi_in, 4'b0};
            4'd8:  ldi_immediate = {4'h0, imm4_ldi_in, 8'b0};
            4'd12: ldi_immediate = {imm4_ldi_in, 12'b0};
            default: ldi_immediate = 16'h0000;
        endcase
    end
    
    // --- Operand Selection (with Forwarding) ---
    logic [15:0] forwarded_a; // For Rs operand, can be forwarded
    logic [15:0] forwarded_b; // For Rd operand, can be forwarded

    always_comb begin
        case (forward_a_sel_in)
            2'b00:  forwarded_a = rd_data_a_in;       // Use register file data
            2'b01:  forwarded_a = ex_mem_fwd_data_in; // Forward from EX/MEM stage
            2'b10:  forwarded_a = mem_wb_fwd_data_in; // Forward from MEM/WB stage
            default: forwarded_a = rd_data_a_in;
        endcase
    end

    always_comb begin
        case (forward_b_sel_in)
            2'b00:  forwarded_b = rd_data_b_in;       // Use register file data
            2'b01:  forwarded_b = ex_mem_fwd_data_in; // Forward from EX/MEM stage
            2'b10:  forwarded_b = mem_wb_fwd_data_in; // Forward from MEM/WB stage
            default: forwarded_b = rd_data_b_in;
        endcase
    end

    // For STR, the address is in Rd, which is forwarded_b. For CPY, this must be ALU input B.
    // For other R-type ops, the second operand is Rs, which is forwarded_a.
    assign alu_b_reg_operand = mem_write_in ? forwarded_b : forwarded_a;
	 
    // MUX for ALU's second operand
    assign alu_b_operand = alu_src_in ? ldi_immediate : alu_b_reg_operand;

    // ALU A is Rd for SUB, ADD, INV, SHL/R. For STR, this is store data, but unused by ALU.
    assign alu_a_operand = forwarded_b;

    alu alu_inst (
	     .clk(clk),
		  .reset(reset),
        .a(alu_a_operand),
        .b(alu_b_operand),
        .imm(imm4_shamt_in),
        .op(alu_op_in),
        .result(alu_result_out),
        .flags(flags_out),
		  .done(alu_done)
    );
    
    // Pass through signals for next stage
    assign store_data_out = forwarded_a;
    assign reg_write_out  = reg_write_in;
    assign mem_write_out  = mem_write_in;
    assign mem_read_out   = mem_read_in;
    assign mem_to_reg_out = mem_to_reg_in;

    // --- Branch Logic ---
    logic Z, N, C, V;
    // The flags for a conditional branch come from the previous instruction,
    // which is now in the MEM stage. We use forwarded flags.
    assign {V, C, N, Z} = flags_from_mem_in;

    logic cond_eq, cond_ne, cond_ge, cond_gt, cond_le, cond_lt, cond_al;

    // Evaluate all possible conditions based on ALU flags.
    assign cond_eq = (cond_in == 4'b0000) & Z;                  // EQ: Z=1
    assign cond_ne = (cond_in == 4'b0001) & ~Z;                 // NE: Z=0
    assign cond_ge = (cond_in == 4'b0010) & (N == V);            // GE: N=V (signed)
    assign cond_gt = (cond_in == 4'b0011) & ~Z & (N == V);       // GT: Z=0 and N=V (signed)
    assign cond_le = (cond_in == 4'b0100) & (Z | (N != V));      // LE: Z=1 or N!=V (signed)
    assign cond_lt = (cond_in == 4'b0101) & (N != V);            // LT: N!=V (signed)
    assign cond_al = (cond_in == 4'b1110);                       // AL: Always

    logic cond_match;
    assign cond_match = cond_eq | cond_ne | cond_ge | cond_gt | cond_le | cond_lt | cond_al;

    // A branch is taken if the opcode is Branch (0xE) AND the condition is met.
    assign branch_taken_out = (alu_op_in == 4'hE) & cond_match;

    assign branch_target_out = alu_b_operand;

endmodule
