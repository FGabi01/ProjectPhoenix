`timescale 1ns / 1ps

// Debounces a noisy input signal (like a mechanical button) and provides
// a clean single-cycle pulse on the rising edge.
module debouncer (
    input  logic clk,
    input  logic reset,
    input  logic noisy_in,
    output logic edge_out // Single-cycle pulse on rising edge
);
    // Debounce for ~10ms at 133MHz. 133e6 * 10e-3 = 1,330,000 clocks.
    // $clog2(1330000) = 21.
    localparam COUNTER_MAX = 21'd1_330_000;
    
    logic [1:0]  sync_reg;
    logic [20:0] counter;
    logic        debounced_level;
    logic        prev_debounced;

    // Synchronizer to prevent metastability
    always_ff @(posedge clk) begin
        sync_reg[0] <= noisy_in;
        sync_reg[1] <= sync_reg[0];
    end
    
    // Debounce FSM
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            counter <= '0;
            debounced_level <= 1'b0;
        end else begin
            if (sync_reg[1] != debounced_level) begin
                if (counter == COUNTER_MAX) begin
                    debounced_level <= ~debounced_level;
                    counter <= '0;
                end else begin
                    counter <= counter + 1;
                end
            end else begin
                counter <= '0;
            end
        end
    end

    // Edge detector
    always_ff @(posedge clk or posedge reset) begin
        if (reset) prev_debounced <= 1'b0;
        else prev_debounced <= debounced_level;
    end
    
    assign edge_out = debounced_level & ~prev_debounced;

endmodule
