//
// Module: seven_seg_decoder
//
// Converts a 4-bit value (0-15) into a 7-segment display pattern.
//
module seven_seg_decoder (
    input  logic [3:0] data_in,      // The number to display (0-9, A-F)
	 input logic dot,
    output logic [7:0] segments_out  // 8 segment signals {dp,g,f,e,d,c,b,a}
);

    // --- Configuration ---
    // Change this line based on your display type
    localparam LED_ON  = 1'b0; // For Common Anode (0 = ON)
    //localparam LED_ON  = 1'b1; // For Common Cathode (1 = ON)
    // ---------------------
    
    localparam LED_OFF = ~LED_ON;
    // This block is "combinational" - it updates instantly
    // when data_in changes.
    always_comb begin
        // {dp, g, f, e, d, c, b, a}
        case (data_in)
            4'h0: segments_out = {~dot, LED_OFF, LED_ON,  LED_ON,  LED_ON,  LED_ON,  LED_ON,  LED_ON};  // 0
            4'h1: segments_out = {~dot, LED_OFF, LED_OFF, LED_OFF, LED_OFF, LED_ON,  LED_ON,  LED_OFF}; // 1
            4'h2: segments_out = {~dot, LED_ON,  LED_OFF, LED_ON,  LED_ON,  LED_OFF, LED_ON,  LED_ON};  // 2
            4'h3: segments_out = {~dot, LED_ON,  LED_OFF, LED_OFF, LED_ON,  LED_ON,  LED_ON,  LED_ON};  // 3
            4'h4: segments_out = {~dot, LED_ON,  LED_ON,  LED_OFF, LED_OFF, LED_ON,  LED_ON,  LED_OFF}; // 4
            4'h5: segments_out = {~dot, LED_ON,  LED_ON,  LED_OFF, LED_ON,  LED_ON,  LED_OFF, LED_ON};  // 5
            4'h6: segments_out = {~dot, LED_ON,  LED_ON,  LED_ON,  LED_ON,  LED_ON,  LED_OFF, LED_ON};  // 6
            4'h7: segments_out = {~dot, LED_OFF, LED_OFF, LED_OFF, LED_OFF, LED_ON,  LED_ON,  LED_ON};  // 7
            4'h8: segments_out = {~dot, LED_ON,  LED_ON,  LED_ON,  LED_ON,  LED_ON,  LED_ON,  LED_ON};  // 8
            4'h9: segments_out = {~dot, LED_ON,  LED_ON,  LED_OFF, LED_ON,  LED_ON,  LED_ON,  LED_ON};  // 9
            4'hA: segments_out = {~dot, LED_ON,  LED_ON,  LED_ON,  LED_OFF, LED_ON,  LED_ON,  LED_ON};  // A
            4'hB: segments_out = {~dot, LED_ON,  LED_ON,  LED_ON,  LED_ON,  LED_ON,  LED_OFF, LED_OFF}; // b
            4'hC: segments_out = {~dot, LED_OFF, LED_ON,  LED_ON,  LED_ON,  LED_OFF, LED_OFF, LED_ON};  // C
            4'hD: segments_out = {~dot, LED_ON,  LED_OFF, LED_ON,  LED_ON,  LED_ON,  LED_ON,  LED_OFF}; // d
            4'hE: segments_out = {~dot, LED_ON,  LED_ON,  LED_ON,  LED_ON,  LED_OFF, LED_OFF, LED_ON};  // E
            4'hF: segments_out = {~dot, LED_ON,  LED_ON,  LED_ON,  LED_OFF, LED_OFF, LED_OFF, LED_ON};  // F
            default: segments_out = {LED_OFF, LED_OFF, LED_OFF, LED_OFF, LED_OFF, LED_OFF, LED_OFF, LED_OFF}; // Off
        endcase
    end

endmodule
