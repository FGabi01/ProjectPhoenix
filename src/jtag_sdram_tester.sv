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

    logic clk_50;
    logic clk_sdram; // Phase shifted for output pin
    logic pll_locked;
    logic controller_reset;

    // Active high reset for controller: (Button Pressed OR PLL Unlock)
    assign controller_reset = ~reset || !pll_locked;

    // PLL Instantiation
    pll_50 pll_inst (
        .areset ( ~reset ),
        .inclk0 ( clk ),
        .c0     ( clk_50 ),   // 0 shift (Logic)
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
        .source_clk ( clk_50 ), 
        .probe      ( {jtag_read_data, jtag_wait_request} ),
        .source     ( {jtag_addr, jtag_write_data, jtag_write_req, jtag_read_req} )
    );
	 
	 logic [23:0] cache_sdram_addr;
	 logic        cache_sdram_read_reg;
	 logic        cache_sdram_write_reg;
	 logic [15:0] cache_sdram_write_data;
	 logic [15:0] sdram_cache_read_data;
	 logic        sdram_cache_wait_request;
	 
	 logic [25:0] heartbeat_counter;
    always_ff @(posedge clk_50) begin
        heartbeat_counter <= heartbeat_counter + 1;
    end
	 
	 assign leds[0] = ~pll_locked;
	 assign leds[1] = controller_reset;
    assign leds[2] = ~jtag_wait_request;
    assign leds[3] = heartbeat_counter[25];
	 
	 l1_cache cache_inst (
	 
	    .clk(clk_50),
		 .reset(controller_reset),
		 // CPU Interface (from JTAG)
		 .cpu_addr(jtag_addr),
		 .cpu_read_req(jtag_read_req),
		 .cpu_write_req(jtag_write_req),
		 .cpu_write_data(jtag_write_data),
		 .cpu_read_data(jtag_read_data),
		 .cpu_wait_request(jtag_wait_request),
		 // SDRAM Interface (to SDRAM Controller)
		 .sdram_addr(cache_sdram_addr),
       .sdram_read_req(cache_sdram_read_req),
       .sdram_write_req(cache_sdram_write_req),
       .sdram_write_data(cache_sdram_write_data),
       .sdram_read_data(sdram_cache_read_data),
       .sdram_wait_request(sdram_cache_wait_request)
	 );

    // --- SDRAM Controller Instantiation ---
    sdram_controller dut (
       .clk          (clk_50),
       .clk_sdram    (clk_sdram),
       .reset        (controller_reset),

       // User Interface
       .addr         (cache_sdram_addr),
       .read_req     (cache_sdram_read_req),
       .write_req    (cache_sdram_write_req),
       .write_data   (cache_sdram_write_data),
       .read_data    (sdram_cache_read_data),
       .wait_request (sdram_cache_wait_request),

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