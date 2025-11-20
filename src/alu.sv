`timescale 1ns / 1ps

module alu (
    input  logic [15:0] a,
    input  logic [15:0] b,
    input  logic [3:0]  imm, // For shifts, unused in this checkpoint
    input  logic [3:0]  op,
    output logic [15:0] result,
    output logic [3:0]  flags // {V, C, N, Z}
);

    // Opcodes for reference
    localparam OP_CPY = 4'b0001;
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
    localparam OP_LDI = 4'b1111;

    // Internal wires for clarity
    logic        carry_out;
    logic        overflow;
    logic        negative;
    logic        zero;

    always_comb begin
        // Default values
        result = 16'h0000;
        carry_out = 1'b0;
        overflow = 1'b0;

        case (op)
            OP_CPY: begin
                result = b;
                // Per ISA, CPY does not affect flags. Clear C and V.
                carry_out = 1'b0;
                overflow = 1'b0;
            end
            OP_ADD: begin
                logic [16:0] sum_internal;
                sum_internal = {1'b0, a} + {1'b0, b};
                result = sum_internal[15:0];
                carry_out = sum_internal[16];
                overflow = (a[15] & b[15] & ~result[15]) | (~a[15] & ~b[15] & result[15]);
            end
            OP_SUB: begin
                result = a - b;
                // C is borrow. C=1 means no borrow.
                carry_out = (a >= b);
                overflow = (a[15] & ~b[15] & ~result[15]) | (~a[15] & b[15] & result[15]);
            end
            OP_MUL: begin
                result = a * b;
                carry_out = 1'b0;
                overflow = 1'b0;
            end
            OP_AND: begin
                result = a & b;
                carry_out = 1'b0;
                overflow = 1'b0;
            end
            OP_OR: begin
                result = a | b;
                carry_out = 1'b0;
                overflow = 1'b0;
            end
            OP_XOR: begin
                result = a ^ b;
                carry_out = 1'b0;
                overflow = 1'b0;
            end
            OP_INV: begin
                result = ~a;
                carry_out = 1'b0;
                overflow = 1'b0;
            end
            OP_SHR: begin
                result = a >> imm;
                carry_out = 1'b0;
                overflow = 1'b0;
            end
            OP_SHL: begin
                result = a << imm;
                carry_out = 1'b0;
                overflow = 1'b0;
            end
            OP_DIV: begin
                if (b == 16'h0000) begin
                    result = 16'hFFFF; // Division by zero
                    overflow = 1'b1;
                end else begin
                    result = a / b;
                    overflow = 1'b0;
                end
                carry_out = 1'b0;
            end
            OP_LDI: begin // Same as ADD
                logic [16:0] sum_internal;
                sum_internal = {1'b0, a} + {1'b0, b};
                result = sum_internal[15:0];
                carry_out = sum_internal[16];
                overflow = (a[15] & b[15] & ~result[15]) | (~a[15] & ~b[15] & result[15]);
            end
            default: begin
                result = 16'h0000;
                carry_out = 1'b0;
                overflow = 1'b0;
            end
        endcase
    end

    // Common flag logic
    assign zero = (result == 16'h0000);
    assign negative = result[15];
    
    // Assign final flags output {V, C, N, Z}
    assign flags = {overflow, carry_out, negative, zero};

endmodule
