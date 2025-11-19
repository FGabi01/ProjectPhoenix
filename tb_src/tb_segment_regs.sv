`timescale 1ns / 1ps

module tb_segment_regs;

    // Inputs
    reg         clk;
    reg         reset;
    reg  [15:0] mmio_addr_in;
    reg  [15:0] mmio_wr_data_in;
    reg         mmio_we_in;

    // Outputs
    wire [7:0]  cs_out;
    wire [7:0]  ds_out;

    // Instantiate DUT
    segment_regs dut (
        .clk(clk),
        .reset(reset),
        .mmio_addr(mmio_addr_in),
        .mmio_wr_data(mmio_wr_data_in),
        .mmio_we(mmio_we_in),
        .cs(cs_out),
        .ds(ds_out)
    );

    // Clock generator
    always #5 clk = ~clk;

    initial begin
        $display("--- Starting Segment Registers Testbench ---");
        clk = 0;
        
        // --- Test 1: Reset ---
        $display("\nTest 1: Applying reset...");
        reset = 1;
        mmio_we_in = 0;
        mmio_addr_in = 16'h0000;
        mmio_wr_data_in = 16'h0000;
        #10;
        $display("Reset state: CS = 0x%h, DS = 0x%h", cs_out, ds_out);
        reset = 0;
        #10;

        // --- Test 2: Write to CS register ---
        $display("\nTest 2: Writing 0xAB to CS register...");
        mmio_we_in = 1;
        mmio_addr_in = 16'hFFF0;
        mmio_wr_data_in = 16'hFFAB; // Upper bits should be ignored
        #10; // After posedge clk
        mmio_we_in = 0;
        #1;
        $display("After write: CS = 0x%h, DS = 0x%h", cs_out, ds_out);

        // --- Test 3: Write to DS register ---
        $display("\nTest 3: Writing 0xCD to DS register...");
        mmio_we_in = 1;
        mmio_addr_in = 16'hFFF1;
        mmio_wr_data_in = 16'hFFCD;
        #10;
        mmio_we_in = 0;
        #1;
        $display("After write: CS = 0x%h, DS = 0x%h", cs_out, ds_out);

        // --- Test 4: Write to a different address ---
        $display("\nTest 4: Writing to unrelated address 0x1234...");
        mmio_we_in = 1;
        mmio_addr_in = 16'h1234;
        mmio_wr_data_in = 16'hFFFF;
        #10;
        mmio_we_in = 0;
        #1;
        $display("After write: CS = 0x%h, DS = 0x%h (should be unchanged)", cs_out, ds_out);

        $display("\n--- Testbench Finished ---");
        $finish;
    end

endmodule
