//
// Module: display_multiplexer
//
// Takes a 16-bit number (4 digits) and drives 4 multiplexed
// 7-segment displays.
//
module display_multiplexer (
    input  logic        clk,     // System clock (e.g., 50MHz)
    input  logic        reset,
    input  logic [15:0] data_in, // 4-digit data {digit3, digit2, digit1, digit0}
	 input  logic [3:0] dot_on,
    
    output logic [7:0] segments, // 7 segment data (shared by all displays)
    output logic [3:0] anodes    // 4 display enable signals {anode3, anode2, anode1, anode0}
);

    // This counter creates the refresh rate.
    // We will use the top 2 bits as our digit selector.
    // A 18-bit counter on a 50MHz clock gives:
    // 50,000,000 / 2^16 = 762.9 Hz refresh rate per digit.
    // This is very fast and will have no flicker.
    localparam COUNTER_BITS = 18;
    logic [COUNTER_BITS-1:0] counter;
    
    always_ff @(posedge clk or posedge reset) begin
        if (reset)
            counter <= '0;
        else
            counter <= counter + 1;
    end
    
    // Select which digit is active (0, 1, 2, or 3)
    logic [1:0] digit_select;
    assign digit_select = counter[COUNTER_BITS-1 : COUNTER_BITS-2]; // Use the top 2 bits
	 
    // --- Anode Selection ---
    // This logic enables *one* display at a time.
    // We use "one-cold" (0 = ON) for common anode.
    always_comb begin
        case (digit_select)
            2'b00:   anodes = 4'b1110; // Enable digit 0
            2'b01:   anodes = 4'b1101; // Enable digit 1
            2'b10:   anodes = 4'b1011; // Enable digit 2
            default: anodes = 4'b0111; // Enable digit 3
        endcase
    end

    // --- Data Selection ---
    // This logic selects the 4-bit "chunk" of data for the
    // currently active digit.
    logic [3:0] current_digit_data;
    always_comb begin
        case (digit_select)
            2'b00:   current_digit_data = data_in[3:0];   // Data for digit 0
            2'b01:   current_digit_data = data_in[7:4];   // Data for digit 1
            2'b10:   current_digit_data = data_in[11:8];  // Data for digit 2
            default: current_digit_data = data_in[15:12]; // Data for digit 3
        endcase
    end
	 
	 logic dot;
	 always_comb begin
        case (digit_select)
            2'b00:   dot = dot_on[0]; // Enable digit 0
            2'b01:   dot = dot_on[1]; // Enable digit 1
            2'b10:   dot = dot_on[2]; // Enable digit 2
            default: dot = dot_on[3]; // Enable digit 3
        endcase
    end


    // --- Instantiate the Decoder ---
    // This wires the selected 4-bit data to the decoder,
    // which in turn drives the 7-segment output pins.
    seven_seg_decoder decoder_inst (
        .data_in      (current_digit_data),
		  .dot			 (dot),
        .segments_out (segments)
    );

endmodule
