`timescale 1ns / 1ps

module alu (
    input  logic        clk,
    input  logic        reset,
    input  logic [15:0] a,
    input  logic [15:0] b,
    input  logic [3:0]  imm,
    input  logic [3:0]  op,
    output logic [15:0] result,
    output logic [3:0]  flags, // {V, C, N, Z}
    output logic        done
);

    // Opcodes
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

    // --- IP Core Wires (Keep your existing LPM instances) ---
    logic [15:0] mult_result;
    logic [15:0] div_result;
    logic [4:0]  cycle_counter;
    logic        is_multi_cycle;
    localparam   LATENCY_MUL = 5'd2;
    localparam   LATENCY_DIV = 5'd16;

    assign is_multi_cycle = (op == OP_MUL) || (op == OP_DIV);

    // --- Instantiate LPM cores (Same as before) ---
    mul u_mult (.clock(clk), .dataa(a), .datab(b), .result(mult_result));
    div  u_div  (.clock(clk), .numer(a), .denom(b), .quotient(div_result), .remain());

    // --- Latency Logic (Same as before) ---
    always_ff @(posedge clk or posedge reset) begin
        if (reset) cycle_counter <= 0;
        else if (is_multi_cycle) begin
            if (cycle_counter < 31) cycle_counter <= cycle_counter + 1;
        end else cycle_counter <= 0;
    end

    always_comb begin
        if (op == OP_MUL) done = (cycle_counter >= LATENCY_MUL);
        else if (op == OP_DIV) done = (cycle_counter >= LATENCY_DIV);
        else done = 1'b1;
    end

    // ============================================================
    // OPTIMIZED COMBINATIONAL LOGIC
    // ============================================================

    logic [15:0] arith_result, logic_result;
    logic        arith_carry, arith_overflow;
    logic [16:0] sum_internal;
    
    logic [15:0] b_mux;
    logic        cin;

    always_comb begin
        // Setup for Hardware Subtraction (A + ~B + 1) vs Addition (A + B + 0)
        if (op == OP_SUB) begin
            b_mux = ~b;     // Invert B for subtraction
            cin   = 1'b1;   // Add 1 (Two's Complement)
        end else begin
            // OP_ADD and OP_LDI
            b_mux = b;
            cin   = 1'b0;
        end
        
        // Perform the math (Result + Carry Bit)
        // The FPGA synthesis tool maps this entire line to a single Adder Block
        sum_internal = {1'b0, a} + {1'b0, b_mux} + cin;
        arith_result = sum_internal[15:0];

        // --- Flag Calculation ---
        
        // Carry / Borrow Logic (ARM Style)
        // For ADD: 1 = Carry occurred
        // For SUB: 1 = No Borrow (Result >= 0), 0 = Borrow (Result < 0)
        // Since we used (A + ~B + 1), sum_internal[16] IS AUTOMATICALLY this flag!
        arith_carry = sum_internal[16]; 
        
        // Overflow Logic (Standard Signed Overflow)
        // Detect if the sign bit flipped incorrectly
        arith_overflow = (op == OP_SUB) ? 
            // Subtraction Overflow: (+A) - (-B) = -Result  OR  (-A) - (+B) = +Result
            ((a[15] & ~b[15] & ~arith_result[15]) | (~a[15] & b[15] & arith_result[15])) : 
            // Addition Overflow:    (+A) + (+B) = -Result  OR  (-A) + (-B) = +Result
            ((a[15] & b[15] & ~arith_result[15]) | (~a[15] & ~b[15] & arith_result[15]));
    end

    // 2. LOGIC UNIT (Uses FPGA LUTs)
    //    Calculated purely in parallel with the adder
    always_comb begin
        case (op)
            OP_AND: logic_result = a & b;
            OP_OR:  logic_result = a | b;
            OP_XOR: logic_result = a ^ b;
            OP_INV: logic_result = ~a;
            OP_SHR: logic_result = a >> imm;
            OP_SHL: logic_result = a << imm;
            OP_CPY: logic_result = b; 
            default: logic_result = 16'h0000;
        endcase
    end

    // ============================================================
    // 3. FINAL MUX & FLAG MASKING
    // ============================================================
    always_comb begin
        // Defaults
        result = 16'h0000;
        flags  = 4'b0000; // {V, C, N, Z}

        case (op)
            // --- Arithmetic Group ---
            OP_ADD, OP_SUB: begin
                result = arith_result;
                flags = {arith_overflow, arith_carry, arith_result[15], (arith_result == 0)};
            end
            
            // --- LDI (Arithmetic but NO Flags) ---
            OP_LDI: begin
                result = arith_result;
                // LDI updates value but explicitly clears flags (or leaves them 0)
					 flags = {1'b0, 1'b0, arith_result[15], (arith_result == 0)};
            end

            // --- Logic Group ---
            OP_AND, OP_OR, OP_XOR, OP_INV: begin
                result = logic_result;
                // Logic ops clear V and C.
                flags = {1'b0, 1'b0, logic_result[15], (logic_result == 0)};
            end

            // --- Logic Group (No Flags) ---
            OP_SHR, OP_SHL, OP_CPY: begin
                result = logic_result;
					 flags = 4'b0000;
            end

            // --- Multi-Cycle Group ---
            OP_MUL: begin
                result = mult_result;
                flags = {1'b0, 1'b0, mult_result[15], (mult_result == 0)};
            end
            OP_DIV: begin
                result = div_result;
                flags = {1'b0, 1'b0, div_result[15], (div_result == 0)};
            end

            default: result = 16'h0000;
        endcase
    end

endmodule
