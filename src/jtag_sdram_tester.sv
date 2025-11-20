// File: src/jtag_sdram_tester.sv
`timescale 1ns / 1ps

module jtag_sdram_tester (
    // System inputs
    input  logic        clk,      // 50MHz input
    input  logic        reset,    // Button (Active Low)
	 output logic [3:0] leds,

    // SDRAM Physical Interface
    output logic        sdram_clk,
    output logic        sdram_cke,
    output logic        sdram_cs_n,
    output logic        sdram_ras_n,
    output logic        sdram_cas_n,
    output logic        sdram_we_n,
    output logic [1:0]  sdram_dqm, // Added DQM
    output logic [1:0]  sdram_ba,
    output logic [11:0] sdram_a,
    inout  wire  [15:0] sdram_dq
);

    logic clk_133;
    logic clk_sdram; // Phase shifted for output pin
    logic pll_locked;
    logic controller_reset;

    // Active high reset for controller: (Button Pressed OR PLL Unlock)
    assign controller_reset = ~reset;// || !pll_locked;

    // PLL Instantiation
    pll pll_inst (
        .areset ( ~reset ),
        .inclk0 ( clk ),
        .c0     ( clk_133 ),   // 0 shift (Logic)
        .c1     ( clk_sdram ), // 3.75ns shift (Output Pin)
        .locked ( pll_locked )
    );

    // --- JTAG Signals ---
    logic [23:0] jtag_addr;
    logic        jtag_read_req;
    logic        jtag_write_req;
    logic [15:0] jtag_write_data;
    wire  [15:0] jtag_read_data;
    wire         jtag_wait_request;

    // --- JTAG Probe Instantiation ---
    // [FIX] Added source_clk connection so the IP runs synchronously
    jtag_probe u0 (
        .source_clk ( clk_133 ), 
        .probe      ( {jtag_read_data, jtag_wait_request} ),
        .source     ( {jtag_addr, jtag_write_data, jtag_write_req, jtag_read_req} )
    );
	 
	 logic [25:0] heartbeat_counter;
    always_ff @(posedge clk_133) begin
        heartbeat_counter <= heartbeat_counter + 1;
    end
	 
	 assign leds[0] = ~pll_locked;
	 assign leds[1] = controller_reset;
    assign leds[2] = ~jtag_wait_request;
    assign leds[3] = heartbeat_counter[25];

    // --- SDRAM Controller Instantiation ---
    sdram_controller dut (
        .clk          (clk_133),
        .clk_sdram    (clk_sdram),
        .reset        (controller_reset),

        // User Interface
        .addr         (jtag_addr),
        .read_req     (jtag_read_req),
        .write_req    (jtag_write_req),
        .write_data   (jtag_write_data),
        .read_data    (jtag_read_data),
        .wait_request (jtag_wait_request),

        // Physical Interface
        .sdram_clk    (sdram_clk),
        .sdram_cke    (sdram_cke),
        .sdram_cs_n   (sdram_cs_n),
        .sdram_ras_n  (sdram_ras_n),
        .sdram_cas_n  (sdram_cas_n),
        .sdram_we_n   (sdram_we_n),
        .sdram_dqm    (sdram_dqm),
        .sdram_ba     (sdram_ba),
        .sdram_a      (sdram_a),
        .sdram_dq     (sdram_dq)
    );

endmodule