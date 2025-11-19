`timescale 1ns / 1ps

module tb_reg_file;

    // Inputs
    reg         clk;
    reg         reset;
    reg  [3:0]  wr_addr_in;
    reg  [15:0] wr_data_in;
    reg         we_in;
    reg  [3:0]  rd_addr_a_in;
    reg  [3:0]  rd_addr_b_in;

    // Outputs
    wire [15:0] rd_data_a_out;
    wire [15:0] rd_data_b_out;

    // Instantiate the DUT
    reg_file dut (
        .clk(clk),
        .reset(reset),
        .wr_addr(wr_addr_in),
        .wr_data(wr_data_in),
        .we(we_in),
        .rd_addr_a(rd_addr_a_in),
        .rd_data_a(rd_data_a_out),
        .rd_addr_b(rd_addr_b_in),
        .rd_data_b(rd_data_b_out)
    );

    // Clock generator
    always #5 clk = ~clk;

    initial begin
        $display("--- Starting Register File Testbench ---");
        clk = 0;
        reset = 1;
        #10;
        reset = 0;
        #10;

        // --- Test 1: Write to R1 and read back from both ports ---
        $display("\nTest 1: Writing 0xABCD to R1...");
        we_in = 1;
        wr_addr_in = 4'd1;
        wr_data_in = 16'hABCD;
        rd_addr_a_in = 4'd1;
        rd_addr_b_in = 4'd1;
        #10; // After posedge clk, write should be complete.
        we_in = 0; // De-assert write enable
        #1; // Allow combinatorial read to settle
        $display("Read Port A (R1): 0x%h", rd_data_a_out);
        $display("Read Port B (R1): 0x%h", rd_data_b_out);
        
        // --- Test 2: Write to R5, read R1 and R5 ---
        $display("\nTest 2: Writing 0x1234 to R5, reading R1 and R5...");
        we_in = 1;
        wr_addr_in = 4'd5;
        wr_data_in = 16'h1234;
        rd_addr_a_in = 4'd1; // Read R1
        rd_addr_b_in = 4'd5; // Read R5
        #10;
        we_in = 0;
        #1;
        $display("Read Port A (R1): 0x%h", rd_data_a_out);
        $display("Read Port B (R5): 0x%h", rd_data_b_out);
        
        // --- Test 3: Attempt to write to R0 ---
        $display("\nTest 3: Attempting to write 0xFFFF to R0...");
        we_in = 1;
        wr_addr_in = 4'd0;
        wr_data_in = 16'hFFFF;
        rd_addr_a_in = 4'd0;
        rd_addr_b_in = 4'd0;
        #10;
        we_in = 0;
        #1;
        $display("Read Port A (R0): 0x%h", rd_data_a_out);
        $display("Read Port B (R0): 0x%h", rd_data_b_out);

        $display("\n--- Testbench Finished ---");
        $finish;
    end

endmodule
