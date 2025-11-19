`timescale 1ns / 1ps

module tb_pc_unit;

    // Inputs
    reg         clk;
    reg         reset;
    reg         branch_taken_in;
    reg         pc_stall_in;
    reg  [15:0] branch_offset_in;
    reg  [7:0]  cs_in;

    // Outputs
    wire [15:0] pc_out;
    wire [23:0] physical_pc_out;

    // Instantiate DUT
    pc_unit dut (
        .clk(clk),
        .reset(reset),
        .branch_taken(branch_taken_in),
        .pc_stall(pc_stall_in),
        .branch_offset(branch_offset_in),
        .cs(cs_in),
        .pc_out(pc_out),
        .physical_pc_out(physical_pc_out)
    );

    // Clock generator
    always #5 clk = ~clk;

    initial begin
        $display("--- Starting PC Unit Testbench ---");
        clk = 0;
        cs_in = 8'h1A; // Arbitrary CS value

        // --- Test 1: Reset ---
        $display("\nTest 1: Applying reset...");
        reset = 1;
        branch_taken_in = 0;
        pc_stall_in = 0;
        branch_offset_in = 16'h0000;
        #10;
        $display("Reset state: PC = 0x%h, Physical PC = 0x%h", pc_out, physical_pc_out);
        reset = 0;
        #10; // PC is now 0x0000

        // --- Test 2: Sequential Increment ---
        $display("\nTest 2: Sequential incrementing...");
        #10; // PC -> 1
        #10; // PC -> 2
        $display("PC after 2 cycles: 0x%h", pc_out);

        // --- Test 3: Stall ---
        $display("\nTest 3: Stalling for 2 cycles...");
        pc_stall_in = 1;
        #10; // PC stays 2
        #10; // PC stays 2
        pc_stall_in = 0;
        $display("PC after stall: 0x%h", pc_out);
        #10; // PC -> 3
        $display("PC after stall and one cycle: 0x%h", pc_out);
        
        // --- Test 4: Branch Taken ---
        $display("\nTest 4: Branching with offset 10...");
        branch_taken_in = 1;
        branch_offset_in = 16'd10; // PC should jump to 3 + 1 + 10 = 14
        #10;
        branch_taken_in = 0;
        $display("PC after branch: 0x%h", pc_out);
        
        // --- Test 5: Wrapping ---
        $display("\nTest 5: PC wrapping...");
        branch_taken_in = 1;
        branch_offset_in = 16'hFFFE - 14 - 1; // Jump to FFFE
        #10;
        branch_taken_in = 0;
        $display("PC after jump to 0xFFFE: 0x%h", pc_out);
        #10; // PC -> FFFF
        $display("PC at 0xFFFF: 0x%h", pc_out);
        #10; // PC -> 0000
        $display("PC wrapped to 0x0000: 0x%h", pc_out);

        $display("\n--- Testbench Finished ---");
        $finish;
    end
endmodule
