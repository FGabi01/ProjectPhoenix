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
    
    // Mock SDRAM model
    reg [15:0] memory_array [0:4095];
    reg [15:0] sdram_dq_out;
    reg        sdram_dq_oe;
    reg [2:0]  cas_counter;
    reg [11:0] active_row [0:3]; // One active row per bank
    
    // Command decoding from command monitor
    logic active_cmd, read_cmd, write_cmd;
    assign active_cmd = {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} == 4'b0011;
    assign read_cmd   = {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} == 4'b0101;
    assign write_cmd  = {sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n} == 4'b0100;

    // Simplified address mapping for the model's memory
    function automatic [11:0] get_model_addr(input [1:0] bank, input [11:0] row, input [11:0] col);
        return {bank, row[7:0], col[1:0]}; // Use parts of addr to fit in 4k model memory
    endfunction

    assign sdram_dq = sdram_dq_oe ? sdram_dq_out : 16'bz;

    always @(posedge clk) begin
        if (reset) begin
            sdram_dq_oe <= 1'b0;
            cas_counter <= 0;
        end else begin
            // Latch active row for the specified bank
            if (active_cmd) begin
                active_row[sdram_ba] <= sdram_a;
            end

            // Write data to model memory
            if (write_cmd) begin
                memory_array[get_model_addr(sdram_ba, active_row[sdram_ba], sdram_a)] <= sdram_dq;
            end

            // Start CAS counter on read command
            if (read_cmd) begin
                cas_counter <= dut.T_CAS; // Start CAS countdown
            end else if (cas_counter > 0) begin
                cas_counter <= cas_counter - 1;
                // Drive data bus when counter reaches 1 (data valid on next cycle)
                if (cas_counter == 1) begin
                    sdram_dq_out <= memory_array[get_model_addr(sdram_ba, active_row[sdram_ba], sdram_a)];
                    sdram_dq_oe <= 1'b1;
                end
            end else begin
                // Stop driving the data bus
                sdram_dq_oe <= 1'b0;
            end
        end
    end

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
