`timescale 1ns / 1ps

module tb_sdram;
    
    reg clk, reset;
    
    // Controller interface
    reg  [23:0] addr_in;
    reg         read_req_in, write_req_in;
    reg  [15:0] write_data_in;
    wire [15:0] read_data_out;
    wire        wait_request_out;
    
    // SDRAM wires
    wire sdram_clk, sdram_cke, sdram_cs_n;
    wire sdram_ras_n, sdram_cas_n, sdram_we_n;
    wire [1:0] sdram_ba;
    wire [11:0] sdram_a;
    wire [15:0] sdram_dq;

    sdram_controller dut (
        .clk(clk), .reset(reset),
        .addr(addr_in), .read_req(read_req_in), .write_req(write_req_in),
        .write_data(write_data_in), .read_data(read_data_out),
        .wait_request(wait_request_out),
        .sdram_clk(sdram_clk), .sdram_cke(sdram_cke), .sdram_cs_n(sdram_cs_n),
        .sdram_ras_n(sdram_ras_n), .sdram_cas_n(sdram_cas_n), .sdram_we_n(sdram_we_n),
        .sdram_ba(sdram_ba), .sdram_a(sdram_a), .sdram_dq(sdram_dq)
    );
    
    // The instantiated sdram_model below handles all SDRAM behavior.

    // Clock
    always #5 clk = ~clk;

    initial begin
        $display("--- Starting SDRAM Controller Testbench ---");
        clk=0; reset=1;
        #10;
        reset=0;
        
        // Let initialization run (200us @ 100MHz = 20000 cycles)
        $display("Waiting for SDRAM initialization...");
        @(posedge clk);
        wait (dut.state == dut.S_IDLE);
        $display("Initialization complete, controller is IDLE.");

        // --- Test 1: Write a value ---
        $display("\n--- Test 1: Write 0xCAFE to 0x123456 ---");
        addr_in = 24'h123456;
        write_data_in = 16'hCAFE;
        write_req_in = 1'b1;
        #10;
        write_req_in = 1'b0;
        wait (wait_request_out == 1'b0);
        $display("Write cycle finished.");

        // --- Test 2: Read it back and verify ---
        #100;
        $display("\n--- Test 2: Read from 0x123456 ---");
        addr_in = 24'h123456;
        read_req_in = 1'b1;
        #10;
        read_req_in = 1'b0;
        wait (wait_request_out == 1'b0);
        $display("Read cycle finished. Data read: 0x%h", read_data_out);
        
        if (read_data_out === 16'hCAFE) begin
            $display("SUCCESS: Read data matches written data!");
        end else begin
            $display("FAILURE: Read data (0x%h) does not match written data (0x%h)!", read_data_out, 16'hCAFE);
        end

        $display("\n--- Testbench Finished ---");
        $finish;
    end

    // Monitor for SDRAM commands
    always @(posedge clk) begin
        if (!reset) begin
            casez({sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n})
                4'b0000: $display("@%0t: CMD=LOAD_MODE_REG A=0x%h", $time, sdram_a);
                4'b0001: $display("@%0t: CMD=AUTO_REFRESH", $time);
                4'b0010: $display("@%0t: CMD=PRECHARGE BA=0x%h A=0x%h", $time, sdram_ba, sdram_a);
                4'b0011: $display("@%0t: CMD=ACTIVE BA=0x%h A(row)=0x%h", $time, sdram_ba, sdram_a);
                4'b0100: $display("@%0t: CMD=WRITE BA=0x%h A(col)=0x%h", $time, sdram_ba, sdram_a);
                4'b0101: $display("@%0t: CMD=READ BA=0x%h A(col)=0x%h", $time, sdram_ba, sdram_a);
                4'b0111: ; // NOP
                default: ;
            endcase
        end
    end
endmodule
