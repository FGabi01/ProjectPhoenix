`timescale 1ns / 1ps

module tb_cache;
    reg clk, reset;

    // CPU side signals
    reg [23:0] cpu_addr_in;
    reg        cpu_read_req_in, cpu_write_req_in;
    reg [15:0] cpu_write_data_in;
    wire [15:0] cpu_read_data_out;
    wire       cpu_wait_request_out;

    // SDRAM side signals
    wire [23:0] sdram_addr_out;
    wire        sdram_read_req_out, sdram_write_req_out;
    wire [15:0] sdram_write_data_out;
    reg [15:0]  sdram_read_data_in;
    reg         sdram_wait_request_in;

    // Instantiate the corrected DUT
    l1_cache dut (
        .clk(clk), .reset(reset),
        .cpu_addr(cpu_addr_in), .cpu_read_req(cpu_read_req_in), .cpu_write_req(cpu_write_req_in),
        .cpu_write_data(cpu_write_data_in), .cpu_read_data(cpu_read_data_out), .cpu_wait_request(cpu_wait_request_out),
        .sdram_addr(sdram_addr_out), .sdram_read_req(sdram_read_req_out), .sdram_write_req(sdram_write_req_out),
        .sdram_write_data(sdram_write_data_out), .sdram_read_data(sdram_read_data_in), .sdram_wait_request(sdram_wait_request_in)
    );

    // Clock
    always #5 clk = ~clk;

    // ---------------------------------------------------------
    // ROBUST MOCK SDRAM CONTROLLER
    // ---------------------------------------------------------
    integer delay_counter;
    reg     transaction_active;
    reg     current_op_is_read; // Latch to remember if we are reading

    always @(posedge clk) begin
        if (reset) begin
            sdram_wait_request_in <= 0;
            sdram_read_data_in    <= 16'h0000; // Init to recognizable garbage
            transaction_active    <= 0;
            delay_counter         <= 0;
            current_op_is_read    <= 0;
        end else begin
            // If we are idle and see a request:
            if (!transaction_active && (sdram_read_req_out || sdram_write_req_out)) begin
                transaction_active    <= 1;
                sdram_wait_request_in <= 1;
                delay_counter         <= 3; // Set Delay
                // LATCH the operation type now so we don't lose it
                current_op_is_read    <= sdram_read_req_out; 
            end 
            
            // If a transaction is in progress:
            else if (transaction_active) begin
                if (delay_counter > 0) begin
                    delay_counter <= delay_counter - 1;
                    
                    // When delay finishes:
                    if (delay_counter == 1) begin
                        sdram_wait_request_in <= 0; // Ready!
                        // If it was a read, provide data
                        if (current_op_is_read) begin
                            // Mock Data: Return lower 16 bits of address
                            sdram_read_data_in <= sdram_addr_out[15:0];
                        end
                    end
                end else begin
                    // Transaction complete, return to idle
                    transaction_active <= 0;
                end
            end
        end
    end

    // ---------------------------------------------------------
    // TEST STIMULUS
    // ---------------------------------------------------------
    task apply_and_wait(input logic read, input logic write, input [23:0] addr, input [15:0] wdata);
        @(posedge clk);
        cpu_read_req_in <= read;
        cpu_write_req_in <= write;
        cpu_addr_in <= addr;
        cpu_write_data_in <= wdata;
        @(posedge clk);
        cpu_read_req_in <= 0;
        cpu_write_req_in <= 0;
        
        // Wait for busy then wait for done
        #1; 
        wait(cpu_wait_request_out == 1);
        wait(cpu_wait_request_out == 0);
        @(posedge clk); // One buffer cycle
    endtask
    
    initial begin
        $display("--- Starting Cache Testbench ---");
        clk=0; reset=1;
        cpu_read_req_in=0; cpu_write_req_in=0;
        sdram_wait_request_in=0; 
        
        #20; reset=0;
        
        // --- Test 1: Read Miss ---
        $display("\nTest 1: Read Miss on Addr 0x111111");
        apply_and_wait(1, 0, 24'h111111, 16'h0);
        $display("Read Miss finished. Data: 0x%h (expected 0x1111)", cpu_read_data_out);
        // Assertion Check
        if (cpu_read_data_out !== 16'h1111) $error("FAILURE: Test 1 returned wrong data");

        // --- Test 2: Read Hit ---
        $display("\nTest 2: Read Hit on Addr 0x111111");
        apply_and_wait(1, 0, 24'h111111, 16'h0);
        $display("Read Hit finished. Data: 0x%h (expected 0x1111)", cpu_read_data_out);
        if (cpu_read_data_out !== 16'h1111) $error("FAILURE: Test 2 returned wrong data");

        // --- Test 3: Write Miss ---
        $display("\nTest 3: Write Miss on Addr 0x222222");
        apply_and_wait(0, 1, 24'h222222, 16'hBEEF);
        $display("Write Miss finished.");
        
        // --- Test 4: Write Hit ---
        $display("\nTest 4: Write Hit on Addr 0x111111");
        apply_and_wait(0, 1, 24'h111111, 16'hCAFE);
        $display("Write Hit finished.");
        
        // --- Test 5: Read Verification ---
        $display("\nTest 5: Read Hit on Addr 0x111111");
        apply_and_wait(1, 0, 24'h111111, 16'h0);
        $display("Read Hit finished. Data: 0x%h (expected 0xCAFE)", cpu_read_data_out);
        if (cpu_read_data_out !== 16'hCAFE) $error("FAILURE: Test 5 returned wrong data");
        
        $display("\n--- Testbench Finished ---");
        $finish;
    end
endmodule