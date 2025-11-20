`timescale 1ns / 1ps

// UART Receiver (115200 Baud, 8-N-1)
module uart_rx #(
    parameter CLKS_PER_BIT = 868 // for 115200 baud @ 100MHz (100e6/115200)
) (
    input  logic        clk,
    input  logic        reset,
    input  logic        rx_serial_in,
    output logic [7:0]  rx_data_out,
    output logic        rx_data_valid
);
    typedef enum logic [2:0] {S_IDLE, S_START, S_DATA, S_STOP, S_VALID} state_t;
    state_t state;

    logic [15:0] clk_counter;
    logic [2:0]  bit_counter;
    logic [7:0]  data_reg;

    assign rx_data_out = data_reg;
    assign rx_data_valid = (state == S_VALID);

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= S_IDLE;
            clk_counter <= 0;
            bit_counter <= 0;
            data_reg <= 0;
        end else begin
            case (state)
                S_IDLE: begin
                    clk_counter <= 0;
                    bit_counter <= 0;
                    // Look for start bit (high to low transition)
                    if (rx_serial_in == 1'b0) begin
                        state <= S_START;
                    end
                end
                S_START: begin
                    // Wait for half a bit period to sample in the middle
                    if (clk_counter == (CLKS_PER_BIT / 2) - 1) begin
                        clk_counter <= 0;
                        if (rx_serial_in == 1'b0) begin // Confirm it's a start bit
                            state <= S_DATA;
                        end else begin
                            state <= S_IDLE; // False start bit, go back to idle
                        end
                    end else begin
                        clk_counter <= clk_counter + 1;
                    end
                end
                S_DATA: begin
                    // Wait for a full bit period
                    if (clk_counter == CLKS_PER_BIT - 1) begin
                        clk_counter <= 0;
                        data_reg[bit_counter] <= rx_serial_in;
                        if (bit_counter == 7) begin
                            bit_counter <= 0;
                            state <= S_STOP;
                        end else begin
                            bit_counter <= bit_counter + 1;
                        end
                    end else begin
                        clk_counter <= clk_counter + 1;
                    end
                end
                S_STOP: begin
                    // Wait for a full bit period for the stop bit
                    if (clk_counter == CLKS_PER_BIT - 1) begin
                        clk_counter <= 0;
                        if (rx_serial_in == 1'b1) begin // Check for valid stop bit
                            state <= S_VALID;
                        end else begin
                            // Framing error, but we'll ignore for now and still present data
                            state <= S_VALID; 
                        end
                    end else begin
                        clk_counter <= clk_counter + 1;
                    end
                end
                S_VALID: begin
                    // Data is valid for one clock cycle
                    state <= S_IDLE;
                end
            endcase
        end
    end
endmodule
