`timescale 1ns / 1ps

// UART Transmitter (115200 Baud, 8-N-1)
module uart_tx #(
    parameter CLKS_PER_BIT = 868 // for 115200 baud @ 100MHz (100e6/115200)
) (
    input  logic        clk,
    input  logic        reset,
    input  logic [7:0]  tx_data_in,
    input  logic        tx_start,
    output logic        tx_serial_out,
    output logic        tx_busy
);
    typedef enum logic [1:0] {S_IDLE, S_START, S_DATA, S_STOP} state_t;
    state_t state;

    logic [15:0] clk_counter;
    logic [2:0]  bit_counter;
    logic [7:0]  data_reg;
    logic        tx_reg;

    assign tx_busy = (state != S_IDLE);
    assign tx_serial_out = tx_reg;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= S_IDLE;
            clk_counter <= 0;
            bit_counter <= 0;
            data_reg <= 0;
            tx_reg <= 1'b1;
        end else begin
            case (state)
                S_IDLE: begin
                    tx_reg <= 1'b1;
                    clk_counter <= 0;
                    bit_counter <= 0;
                    if (tx_start) begin
                        data_reg <= tx_data_in;
                        state <= S_START;
                    end
                end
                S_START: begin
                    tx_reg <= 1'b0; // Start bit
                    if (clk_counter == CLKS_PER_BIT - 1) begin
                        clk_counter <= 0;
                        state <= S_DATA;
                    end else begin
                        clk_counter <= clk_counter + 1;
                    end
                end
                S_DATA: begin
                    tx_reg <= data_reg[bit_counter];
                    if (clk_counter == CLKS_PER_BIT - 1) begin
                        clk_counter <= 0;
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
                    tx_reg <= 1'b1; // Stop bit
                    if (clk_counter == CLKS_PER_BIT - 1) begin
                        clk_counter <= 0;
                        state <= S_IDLE;
                    end else begin
                        clk_counter <= clk_counter + 1;
                    end
                end
            endcase
        end
    end
endmodule
