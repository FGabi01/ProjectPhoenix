`timescale 1ns / 1ps

module tb_uart;

    reg clk, reset;

    // UART TX Interface
    reg [7:0] tx_data_in;
    reg       tx_start;
    wire      tx_serial_out;
    wire      tx_busy;

    uart_tx dut (
        .clk(clk),
        .reset(reset),
        .tx_data_in(tx_data_in),
        .tx_start(tx_start),
        .tx_serial_out(tx_serial_out),
        .tx_busy(tx_busy)
    );

    // Clock generator
    always #5 clk = ~clk;

    // Task to send a byte
    task send_byte(input [7:0] data);
        $display("@%0t: Sending byte 0x%h ('%s')", $time, data, data);
        wait (tx_busy == 1'b0);
        @(posedge clk);
        tx_data_in <= data;
        tx_start <= 1'b1;
        @(posedge clk);
        tx_start <= 1'b0;
        wait (tx_busy == 1'b1); // Wait for transmission to start
        wait (tx_busy == 1'b0); // Wait for transmission to end
        $display("@%0t: Finished sending byte 0x%h", $time, data);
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

        // Send a few bytes
        send_byte(8'h41);
        #2000;
        send_byte(8'h42);
        #2000;
        send_byte(8'h43);

        #100000;

        $display("\n--- Testbench Finished ---");
        $finish;
    end

    // Monitor for changes on serial line
    always @(tx_serial_out) begin
        $display("@%0t: tx_serial_out changed to %b", $time, tx_serial_out);
    end

endmodule
