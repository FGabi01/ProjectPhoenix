`timescale 1ns / 1ps

module tb_alu;

    // ALU inputs
    reg [15:0] a_in;
    reg [15:0] b_in;
    reg [3:0]  imm_in;
    reg [3:0]  op_in;
    
    // ALU outputs
    wire [15:0] result_out;
    wire [3:0]  flags_out; // {V, C, N, Z}

    // Instantiate the ALU
    alu dut (
        .a(a_in),
        .b(b_in),
        .imm(imm_in),
        .op(op_in),
        .result(result_out),
        .flags(flags_out)
    );
    
    // Opcodes for tests
    localparam OP_CPY = 4'b0001;
    localparam OP_ADD = 4'b0100;
    localparam OP_SUB = 4'b0101;
    localparam OP_AND = 4'b1000;
    localparam OP_OR  = 4'b1001;
    localparam OP_XOR = 4'b1010;
    localparam OP_INV = 4'b1011;
    localparam OP_SHR = 4'b1100;
    localparam OP_SHL = 4'b1101;
    localparam OP_LDI = 4'b1111;

    initial begin
        $display("--- Starting ALU Testbench ---");
        
        // --- Test ADD ---
        $display("\nTesting ADD...");
        a_in = 16'h0001; b_in = 16'h0002; op_in = OP_ADD; #10;
        $display("ADD: 0x%h + 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);
        
        // Test Zero flag
        a_in = 16'hFFFF; b_in = 16'h0001; op_in = OP_ADD; #10;
        $display("ADD (Zero): 0x%h + 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);
        
        // Test Negative flag
        a_in = 16'h8000; b_in = 16'h0001; op_in = OP_ADD; #10;
        $display("ADD (Neg): 0x%h + 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);
        
        // Test Carry flag
        a_in = 16'hFFFF; b_in = 16'hFFFF; op_in = OP_ADD; #10;
        $display("ADD (Carry): 0x%h + 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);
        
        // Test Overflow flag
        a_in = 16'h7FFF; b_in = 16'h0001; op_in = OP_ADD; #10;
        $display("ADD (Overflow): 0x%h + 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);

        // --- Test SUB ---
        $display("\nTesting SUB...");
        a_in = 16'h0005; b_in = 16'h0002; op_in = OP_SUB; #10;
        $display("SUB: 0x%h - 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);
        
        // Test Borrow (no carry)
        a_in = 16'h0002; b_in = 16'h0005; op_in = OP_SUB; #10;
        $display("SUB (Borrow): 0x%h - 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);

        // --- Test Logical Ops ---
        $display("\nTesting LOGICAL...");
        a_in = 16'hF0F0; b_in = 16'h0F0F; op_in = OP_AND; #10;
        $display("AND: 0x%h & 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);
        
        a_in = 16'hF0F0; b_in = 16'h0F0F; op_in = OP_OR; #10;
        $display("OR: 0x%h | 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);
        
        a_in = 16'hF0F0; b_in = 16'h0F0F; op_in = OP_XOR; #10;
        $display("XOR: 0x%h ^ 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);
        
        a_in = 16'hAAAA; b_in = 16'h0000; op_in = OP_INV; #10;
        $display("INV: ~0x%h = 0x%h, Flags: %b", a_in, result_out, flags_out);

        // --- Test CPY ---
        $display("\nTesting CPY...");
        a_in = 16'h1234; b_in = 16'hABCD; op_in = OP_CPY; #10;
        $display("CPY: result = 0x%h, Flags: %b", result_out, flags_out);

        // --- Test Shifts ---
        $display("\nTesting SHIFTS...");
        a_in = 16'h0001; imm_in = 4'd4; op_in = OP_SHL; #10;
        $display("SHL: 0x%h << %d = 0x%h, Flags: %b", a_in, imm_in, result_out, flags_out);
        a_in = 16'h0001; imm_in = 4'd8; op_in = OP_SHL; #10;
        $display("SHL: 0x%h << %d = 0x%h, Flags: %b", a_in, imm_in, result_out, flags_out);
        a_in = 16'h0001; imm_in = 4'd12; op_in = OP_SHL; #10;
        $display("SHL: 0x%h << %d = 0x%h, Flags: %b", a_in, imm_in, result_out, flags_out);
        a_in = 16'hF000; imm_in = 4'd4; op_in = OP_SHR; #10;
        $display("SHR: 0x%h >> %d = 0x%h, Flags: %b", a_in, imm_in, result_out, flags_out);
        
        // --- Test LDI ---
        $display("\nTesting LDI...");
        a_in = 16'h1000; b_in = 16'h0F00; op_in = OP_LDI; #10;
        $display("LDI: 0x%h + 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);
        // Test that flags are not set on overflow/carry
        a_in = 16'h7FFF; b_in = 16'h0001; op_in = OP_LDI; #10;
        $display("LDI (No Overflow): 0x%h + 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);
        a_in = 16'hFFFF; b_in = 16'h0001; op_in = OP_LDI; #10;
        $display("LDI (No Carry): 0x%h + 0x%h = 0x%h, Flags: %b", a_in, b_in, result_out, flags_out);
        
        $display("\n--- Testbench Finished ---");
        $finish;
    end
endmodule
