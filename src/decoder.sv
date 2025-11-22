`timescale 1ns / 1ps

module decoder (
    input  logic [15:0] instr,
    input  logic [3:0]  flags, // {V, C, N, Z}

    // Control Signals
    output logic [3:0]  alu_op,
    output logic        alu_src,    // 0: RegB, 1: Imm (for LDI)
    output logic        reg_write,
    output logic        mem_write,
    output logic        mem_read,
    output logic        mem_to_reg, // 0: ALU_result, 1: Mem_data
    output logic        branch,

    // Decoded fields from instruction
    output logic [3:0]  rd_addr,    // Destination register addr
    output logic [3:0]  rs_addr,    // Source register 'Rs' addr
    output logic [3:0]  imm4_shamt, // 4-bit Immediate for I-Type shifts
    output logic [3:0]  imm4_ldi,   // 4-bit Immediate for L-Type LDI
    output logic [3:0]  shamt_ldi,  // 4-bit Shift amount for L-Type LDI
    output logic        illegal_op_exception,
    output logic        halt_request
);

    // Opcodes from ISA
    localparam OP_HLT = 4'b0000;
    localparam OP_CPY = 4'b0001;
    localparam OP_LDR = 4'b0010;
    localparam OP_STR = 4'b0011;
    localparam OP_ADD = 4'b0100;
    localparam OP_SUB = 4'b0101;
    localparam OP_MUL = 4'b0110;
    localparam OP_DIV = 4'b0111;
    localparam OP_AND = 4'b1000;
    localparam OP_OR  = 4'b1001;
    localparam OP_XOR = 4'b1010;
    localparam OP_INV = 4'b1011;
    localparam OP_SHR = 4'b1100;
    localparam OP_SHL = 4'b1101;
    localparam OP_B   = 4'b1110;
    localparam OP_LDI = 4'b1111;

    logic [3:0] opcode;
    logic [3:0] cond;
    logic cond_met;

    assign opcode = instr[15:12];
    assign cond   = instr[11:8];

    // Condition Check Logic
    function automatic logic check_cond(input logic [3:0] cond_in, input logic [3:0] flags_in);
        logic v, n, z;
        v = flags_in[3];
        n = flags_in[1];
        z = flags_in[0];
        case (cond_in)
            4'b0000: return z;           // EQ
            4'b0001: return ~z;          // NE
            4'b0010: return (n == v);    // GE
            4'b0011: return (~z) & (n == v); // GT
            4'b0100: return z | (n != v);    // LE
            4'b0101: return (n != v);    // LT
            4'b1110: return 1'b1;        // AL (Always)
            4'b1111: return 1'b0;        // NV (Never)
            default: return 1'b1;        // Default to Always for other codes
        endcase
    endfunction

    assign cond_met = check_cond(cond, flags);

    // Main Decoder Logic
    always_comb begin
        // Set default (NOP-like) values
        alu_op     = 4'b0000;
        alu_src    = 1'b0;
        reg_write  = 1'b0;
        mem_write  = 1'b0;
        mem_read   = 1'b0;
        mem_to_reg = 1'b0;
        branch     = 1'b0;
        illegal_op_exception = 1'b0;
        halt_request = 1'b0;

        case (opcode)
            OP_CPY, OP_ADD, OP_SUB, OP_AND, OP_OR, OP_XOR, OP_INV, OP_MUL, OP_DIV: begin
                reg_write = cond_met;
                alu_op    = opcode;
            end
            OP_LDR: begin
                reg_write  = cond_met;
                mem_read   = cond_met;
                mem_to_reg = 1'b1;
                alu_op     = OP_CPY; // Pass Rs (address) through ALU
            end
            OP_STR: begin
                mem_write = cond_met;
                alu_op    = OP_CPY; // Pass Rd (address) through ALU
            end
            OP_SHR, OP_SHL: begin
                reg_write = cond_met;
                alu_op    = opcode;
                // Note: alu_src is 0, shift immediate is on a separate ALU port
            end
            OP_B: begin
                branch = cond_met;
					 alu_op = opcode;
            end
            OP_LDI: begin
                reg_write = 1'b1; // Unconditional
                alu_src   = 1'b1; // Use immediate for operand B
                alu_op    = OP_LDI;
            end
            OP_HLT: begin
                halt_request = cond_met;
            end
            default: begin // Undefined opcodes are exceptions
                illegal_op_exception = 1'b1;
            end
        endcase
    end

    // Register Address and Immediate Field Decoding
    assign rd_addr    = (opcode == OP_LDI) ? instr[11:8] : instr[7:4];
    assign rs_addr    = (opcode == OP_B) ? instr[7:4] : instr[3:0];
    assign imm4_shamt = instr[3:0];
    assign imm4_ldi   = instr[7:4];
    assign shamt_ldi  = instr[3:0];
endmodule
