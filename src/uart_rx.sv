module uart_rx #(
    parameter CLKS_PER_BIT = 434
) (
    input  logic        clk,
    input  logic        reset,
    input  logic        rx_serial_in,
    output logic [7:0]  rx_data_out,
    output logic        rx_data_valid, // This is now a register, not a wire
    input  logic        data_read      // The clear signal from CPU
);
    typedef enum logic [2:0] {S_IDLE, S_START, S_DATA, S_STOP} state_t;
    state_t state;

    logic [15:0] clk_counter;
    logic [7:0]  bit_counter;

    // 1. Separate the Flag Logic from the FSM
    // This ensures the signal stays High indefinitely until YOU read it,
    // but allows the FSM to go back to work immediately.
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            rx_data_valid <= 1'b0;
        end else begin
            if (data_read) begin
                rx_data_valid <= 1'b0; // Clear flag immediately on read
            end else
				if (state == S_STOP && clk_counter == CLKS_PER_BIT - 1) begin
                rx_data_valid <= 1'b1; // Set flag when data is fully received
            end
        end
    end

    // 2. Standard UART FSM
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            state <= S_IDLE;
            clk_counter <= 0;
            bit_counter <= 0;
            rx_data_out <= 0;
        end else begin
            case (state)
                S_IDLE: begin
                    clk_counter <= 0;
                    bit_counter <= 0;
                    if (rx_serial_in == 1'b0) state <= S_START;
                end

                S_START: begin
                    if (clk_counter == (CLKS_PER_BIT / 2) - 1) begin
                        clk_counter <= 0;
                        if (rx_serial_in == 1'b0) state <= S_DATA;
                        else state <= S_IDLE;
                    end else begin
                        clk_counter <= clk_counter + 1;
                    end
                end

                S_DATA: begin
                    if (clk_counter == CLKS_PER_BIT - 1) begin
                        clk_counter <= 0;
                        rx_data_out[bit_counter] <= rx_serial_in;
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
                    if (clk_counter == CLKS_PER_BIT - 1) begin
                        clk_counter <= 0;
                        state <= S_IDLE; // Go immediately to IDLE to catch next char
                    end else begin
                        clk_counter <= clk_counter + 1;
                    end
                end
            endcase
        end
    end
endmodule