`timescale 1ns / 1ps

module tb_uart;

    reg clk, reset;

    // UART TX Interface
    reg [7:0] tx_data_in;
    reg       tx_start;
    wire      tx_serial_out;
    wire      tx_busy;

    // UART RX Interface
    wire [7:0] rx_data_out;
    wire       rx_data_valid;

    uart_tx dut_tx (
        .clk(clk),
        .reset(reset),
        .tx_data_in(tx_data_in),
        .tx_start(tx_start),
        .tx_serial_out(tx_serial_out),
        .tx_busy(tx_busy)
    );

    uart_rx dut_rx (
        .clk(clk),
        .reset(reset),
        .rx_serial_in(tx_serial_out), // Loopback
        .rx_data_out(rx_data_out),
        .rx_data_valid(rx_data_valid)
    );

    // Clock generator
    always #5 clk = ~clk;

    // Task to send and verify a byte
    task send_and_verify_byte(input [7:0] data);
        $display("@%0t: Sending byte 0x%h ('%s')", $time, data, data);
        wait (tx_busy == 1'b0);
        @(posedge clk);
        tx_data_in <= data;
        tx_start <= 1'b1;
        @(posedge clk);
        tx_start <= 1'b0;
        
        // Wait for receiver to signal data is valid
        wait (rx_data_valid == 1'b1);
        $display("@%0t: Received byte 0x%h", $time, rx_data_out);
        
        if (rx_data_out === data) begin
            $display("SUCCESS: Received data matches sent data!");
        end else begin
            $display("FAILURE: Received 0x%h, expected 0x%h", rx_data_out, data);
        end
        
        @(posedge clk); // Let valid signal go low
        wait (tx_busy == 1'b0); // Wait for transmission to fully end
    endtask

    initial begin
        $display("--- Starting UART Testbench ---");
        clk = 0;
        reset = 1;
        tx_start = 0;
        tx_data_in = 0;
        #20;
        reset = 0;

        #100;

        // Send a few bytes and verify them
        send_and_verify_byte(8'h41); // 'A'
        #2000;
        send_and_verify_byte(8'h42); // 'B'
        #2000;
        send_and_verify_byte(8'h43); // 'C'

        #100000;

        $display("\n--- Testbench Finished ---");
        $finish;
    end

    // Monitor for changes on serial line
    always @(tx_serial_out) begin
        $display("@%0t: tx_serial_out changed to %b", $time, tx_serial_out);
    end

endmodule
