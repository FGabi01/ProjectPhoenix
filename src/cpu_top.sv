`timescale 1ns / 1ps

module cpu_top (
    input  logic clk,
    input  logic reset,
    input  logic [3:0]  key_in,

    // MMIO
    output logic [3:0]  leds,
    output logic [3:0]  seven_seg_anodes,
    output logic [7:0]  seven_seg_segments,
    output logic        uart_tx_out,
    input  logic        uart_rx_in,

    // SDRAM Physical Interface
    output logic        sdram_clk,
    output logic        sdram_cke,
    output logic        sdram_cs_n,
    output logic        sdram_ras_n,
    output logic        sdram_cas_n,
    output logic        sdram_we_n,
	 output logic [1:0]  sdram_dqm,
    output logic [1:0]  sdram_ba,
    output logic [11:0] sdram_a,
    inout  wire  [15:0] sdram_dq
);

    //========================================================================
    //== WIRES AND INTERNAL SIGNALS
    //========================================================================

        // --- PLL and Clocking ---
        logic clk_133;
        logic clk_sdram; // Phase shifted for output pin
        logic pll_locked;
        logic controller_reset;

        // The entire CPU and SDRAM controller will be driven by the 133MHz clock.
        // The reset signal is gated with the PLL lock signal.
        assign controller_reset = ~reset || !pll_locked;

        // This is the PLL IP core generated from the Quartus IP Catalog.
        // It takes the 50MHz `clk` and produces a 133MHz clock (c0)
        // and a phase-shifted 133MHz clock for the SDRAM (c1).
        pll_50 pll_inst (
            .areset ( ~reset ),
            .inclk0 ( clk ),
            .c0     ( clk_133 ),
            .c1     ( clk_sdram ),
            .locked ( pll_locked )
        );

    // --- Pipeline Control ---
    localparam EXCEPTION_VECTOR = 16'hFFFE;
    logic pc_stall;
    logic if_id_stall;
    logic if_id_flush;
    logic id_ex_flush;
    logic id_ex_stall;
    logic branch_taken;
	 logic alu_done;
    logic [15:0] branch_target_addr;
    logic [1:0]  forward_a_sel;
    logic [1:0]  forward_b_sel;


    // --- IF/ID Stage ---
    logic [15:0] if_instr_out;
    logic [15:0] if_pc;
    logic [15:0] id_pc;
    logic [15:0] id_instr;

    // --- ID/EX Stage ---
    logic [3:0]  dec_cond_out;
    logic [3:0]  dec_rs_addr_out, dec_rd_addr_out, dec_alu_op_out;
    logic        dec_illegal_op_exception_out;
    logic        id_halt_request;
    logic [15:0] dec_rd_data_a_out, dec_rd_data_b_out;
    logic        dec_reg_write_out, dec_alu_src_out, dec_mem_write_out;
    logic        dec_mem_read_out, dec_mem_to_reg_out;
    logic [3:0]  dec_imm4_shamt_out, dec_imm4_ldi_out, dec_shamt_ldi_out;

    // --- EX Stage ---
    logic [15:0] ex_pc, ex_rd_data_a, ex_rd_data_b, ex_alu_result;
    logic [3:0]  ex_cond, ex_alu_op, ex_rs_addr, ex_rd_addr;
    logic [3:0]  ex_imm4_shamt, ex_imm4_ldi, ex_shamt_ldi;
    logic        ex_alu_src, ex_reg_write, ex_mem_write, ex_mem_read, ex_mem_to_reg;
    logic        ex_halt_request;
    logic [15:0] ex_store_data;
    logic [3:0]  ex_flags;
	 

    // --- MEM Stage ---
    logic ex_mem_reg_write, ex_mem_mem_write, ex_mem_mem_read, ex_mem_mem_to_reg;
    logic [15:0] mem_alu_result, mem_store_data;
    logic [3:0]  mem_flags, mem_rd_addr;
    logic        mem_reg_write, mem_mem_write, mem_mem_read, mem_mem_to_reg;
    logic [15:0] mem_read_data;

    // --- L1 Cache and Memory Stall ---
    // Instruction fetch interface
    logic [23:0] if_phys_addr;
    logic        if_read_req;
    logic [15:0] if_read_data;
    logic        if_wait_request;
    
    // Data memory interface (from MEM stage)
    logic [23:0] phys_addr;
    logic [15:0] cache_read_data;
    logic        cache_wait_request;
    logic        mem_to_cache_read_req;
    logic        mem_to_cache_write_req;
    logic [15:0] mem_to_cache_write_data;

    // --- L1 Cache to SDRAM Controller Interface ---
    logic [23:0] cache_to_sdram_addr;
    logic        cache_to_sdram_read_req;
    logic        cache_to_sdram_write_req;
    logic [15:0] cache_to_sdram_write_data;
    logic [15:0] sdram_to_cache_read_data;
    logic        sdram_to_cache_wait_request;
    logic        mem_stall;
    logic        cpu_is_halted;
    logic        is_halted_reg;
    logic        pipeline_stall;
    logic        final_pc_stall, final_if_id_stall, final_id_ex_flush, final_id_ex_stall;
    
    // --- MMIO Peripherals ---
    logic [15:0] mmio_read_data;
    logic        mmio_write_req;
    logic [15:0] mmio_write_data;
    logic        leds_cs, switches_cs, buzzer_cs, uart_cs;
    logic        seven_seg_cs, ps2_cs, segment_regs_cs;
    logic [3:0]  leds_reg;
    logic        uart_tx_busy;
    logic [7:0]  uart_rx_data;
    logic        uart_rx_data_valid;

    // --- Segment Registers ---
    logic [7:0] cs_out;
    logic [7:0] ds_out;
    
    // --- WB Stage ---
    logic [15:0] wb_mem_read_data, wb_alu_result;
    logic        wb_mem_to_reg;
    logic        wb_reg_write;
    logic [3:0]  wb_wr_addr;
    logic [15:0] wb_wr_data;
	 
	 logic [3:0]  dreg_selector;
    logic [15:0] dreg_value;

    //========================================================================
    //== MODULE INSTANTIATIONS
    //========================================================================

    
    fetch_stage fetch_stage_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .cs_in(cs_out),
        .pc_stall(final_pc_stall),
        .branch_taken(branch_taken),
        .branch_target_addr(branch_target_addr),
        .exception_taken(dec_illegal_op_exception_out),
        .exception_vector(EXCEPTION_VECTOR),
        .if_read_data_in(if_read_data),
        .if_wait_request_in(if_wait_request),
        .if_phys_addr_out(if_phys_addr),
        .if_read_req_out(if_read_req),
        .pc_out(if_pc),
        .instr_out(if_instr_out)
    );

    if_id_reg if_id_reg_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .stall_in(final_if_id_stall),
        .flush_in(final_if_id_flush),
        .pc_in(if_pc),
        .instr_in(if_instr_out),
        .pc_out(id_pc),
        .instr_out(id_instr)
    );

    decode_stage decode_stage_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .pc_in(id_pc),
        .instr_in(id_instr),
        .wb_reg_write(wb_reg_write),
        .wb_wr_addr(wb_wr_addr),
        .wb_wr_data(wb_wr_data),
        .flags_in(mem_flags),
        .dec_cond(dec_cond_out),
        .dec_alu_op(dec_alu_op_out),
        .dec_alu_src(dec_alu_src_out),
        .dec_reg_write(dec_reg_write_out),
        .dec_mem_write(dec_mem_write_out),
        .dec_mem_read(dec_mem_read_out),
        .dec_mem_to_reg(dec_mem_to_reg_out),
        .dec_rd_addr(dec_rd_addr_out),
        .dec_rs_addr(dec_rs_addr_out),
        .dec_rd_data_a(dec_rd_data_a_out),
        .dec_rd_data_b(dec_rd_data_b_out),
        .dec_imm4_shamt(dec_imm4_shamt_out),
        .dec_imm4_ldi(dec_imm4_ldi_out),
        .dec_shamt_ldi(dec_shamt_ldi_out),
        .dec_illegal_op_exception(dec_illegal_op_exception_out),
        .dec_halt_request(id_halt_request),
		  .dread_addr(dreg_selector),
        .dread_data(dreg_value)
    );
	 

    // --- ID/EX Register ---
    id_ex_reg id_ex_reg_inst (
        .clk(clk_133), .reset(controller_reset), .stall_in(final_id_ex_stall), .flush_in(final_id_ex_flush),
        .cond_in(dec_cond_out),
        .pc_in(id_pc), .rd_data_a_in(dec_rd_data_a_out), .rd_data_b_in(dec_rd_data_b_out),
        .rd_addr_in(dec_rd_addr_out), .rs_addr_in(dec_rs_addr_out),
        .imm4_shamt_in(dec_imm4_shamt_out), .imm4_ldi_in(dec_imm4_ldi_out), .shamt_ldi_in(dec_shamt_ldi_out),
        .alu_op_in(dec_alu_op_out), .alu_src_in(dec_alu_src_out), .reg_write_in(dec_reg_write_out),
        .mem_write_in(dec_mem_write_out), .mem_read_in(dec_mem_read_out), .mem_to_reg_in(dec_mem_to_reg_out),
        .halt_request_in(id_halt_request),
        .pc_out(ex_pc), .rd_data_a_out(ex_rd_data_a), .rd_data_b_out(ex_rd_data_b),
        .rd_addr_out(ex_rd_addr), .rs_addr_out(ex_rs_addr),
        .imm4_shamt_out(ex_imm4_shamt), .imm4_ldi_out(ex_imm4_ldi), .shamt_ldi_out(ex_shamt_ldi),
        .cond_out(ex_cond),
        .alu_op_out(ex_alu_op), .alu_src_out(ex_alu_src), .reg_write_out(ex_reg_write),
        .mem_write_out(ex_mem_write), .mem_read_out(ex_mem_read), .mem_to_reg_out(ex_mem_to_reg),
        .halt_request_out(ex_halt_request)
    );

    // --- Execute Stage ---
    logic branch_taken_from_ex;
    execute_stage execute_stage_inst (
	     .clk(clk_133),
		  .reset(controller_reset),
        .flags_from_mem_in(mem_flags),
        .pc_in(ex_pc), .rd_data_a_in(ex_rd_data_a), .rd_data_b_in(ex_rd_data_b),
        .imm4_shamt_in(ex_imm4_shamt), .imm4_ldi_in(ex_imm4_ldi), .shamt_ldi_in(ex_shamt_ldi),
        .cond_in(ex_cond),
        .alu_op_in(ex_alu_op), .alu_src_in(ex_alu_src),
        .reg_write_in(ex_reg_write), .mem_write_in(ex_mem_write), .mem_read_in(ex_mem_read), .mem_to_reg_in(ex_mem_to_reg),
        .forward_a_sel_in(forward_a_sel),
        .forward_b_sel_in(forward_b_sel),
        .ex_mem_fwd_data_in(mem_alu_result),
        .mem_wb_fwd_data_in(wb_wr_data),
        .alu_result_out(ex_alu_result), .flags_out(ex_flags), .store_data_out(ex_store_data),
        .reg_write_out(ex_mem_reg_write), .mem_write_out(ex_mem_mem_write), .mem_read_out(ex_mem_mem_read), .mem_to_reg_out(ex_mem_mem_to_reg),
        .branch_taken_out(branch_taken_from_ex),
        .branch_target_out(branch_target_addr),
		  .alu_done(alu_done)
    );

    // --- EX/MEM Register ---
    ex_mem_reg ex_mem_reg_inst (
        .clk(clk_133), .reset(controller_reset), .stall_in(pipeline_stall),
        .reg_write_in(ex_mem_reg_write), .mem_write_in(ex_mem_mem_write), .mem_read_in(ex_mem_mem_read), .mem_to_reg_in(ex_mem_mem_to_reg),
        .alu_result_in(ex_alu_result), .flags_in(ex_flags), .store_data_in(ex_store_data), .rd_addr_in(ex_rd_addr),
        .reg_write_out(mem_reg_write), .mem_write_out(mem_mem_write), .mem_read_out(mem_mem_read), .mem_to_reg_out(mem_mem_to_reg),
        .alu_result_out(mem_alu_result), .flags_out(mem_flags), .store_data_out(mem_store_data), .rd_addr_out(mem_rd_addr)
    );
    
    // --- Memory Stage ---
    mem_stage mem_stage_inst (
        .clk(clk_133), .reset(controller_reset),
        .ds_in(ds_out),
        .mem_write_in(mem_mem_write), .mem_read_in(mem_mem_read),
        .alu_result_in(mem_alu_result), .store_data_in(mem_store_data),
        .cache_read_data_in(data_from_mem_system),
        .mmio_read_data_in(mmio_read_data),
        .phys_addr_out(phys_addr),
        .cache_read_req_out(mem_to_cache_read_req),
        .cache_write_req_out(mem_to_cache_write_req),
        .cache_write_data_out(mem_to_cache_write_data),
        .mmio_write_req_out(mmio_write_req),
        .mmio_write_data_out(mmio_write_data),
        .mem_read_data_out(mem_read_data)
    );
    
    // --- MEM/WB Register ---
    mem_wb_reg mem_wb_reg_inst (
        .clk(clk_133), .reset(controller_reset), .stall_in(1'b0),
        .reg_write_in(mem_reg_write), .mem_to_reg_in(mem_mem_to_reg),
        .mem_read_data_in(mem_read_data), .alu_result_in(mem_alu_result), .rd_addr_in(mem_rd_addr),
        .reg_write_out(wb_reg_write), .mem_to_reg_out(wb_mem_to_reg),
        .mem_read_data_out(wb_mem_read_data), .alu_result_out(wb_alu_result), .rd_addr_out(wb_wr_addr)
    );

    //========================================================================
    //== MMIO PERIPHERALS
    //========================================================================
    
    mmio_decoder mmio_decoder_inst (
        .addr(mem_alu_result), // Logical address from EX stage
        .leds_cs(leds_cs),
        .keys_cs(), // Unused
        .switches_cs(switches_cs),
        .buzzer_cs(buzzer_cs),
        .uart_cs(uart_cs),
        .seven_seg_cs(seven_seg_cs),
        .ps2_cs(ps2_cs),
        .segment_regs_cs(segment_regs_cs)
    );

    segment_regs segment_regs_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .mmio_addr(mem_alu_result),
        .mmio_wr_data(mmio_write_data),
        .mmio_we(segment_regs_cs && mmio_write_req),
        .cs(cs_out),
        .ds(ds_out)
    );

    // --- LED Register ---
    always_ff @(posedge clk_133 or posedge controller_reset) begin
        if (controller_reset)
            leds_reg <= ~4'b1111; // Default to HIGH (OFF) for active-low LEDs.
        else if (leds_cs && mmio_write_req)
            leds_reg <= mmio_write_data[3:0];
    end
    assign leds[3:0] = ~leds_reg[3:0];
	 //assign leds = ~ex_flags;

    // --- UART Transmitter ---
    // Note: Parameter is calculated for 50MHz clock (50e6 / 115200 = 434).
    uart_tx #( .CLKS_PER_BIT(434) ) uart_tx_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .tx_data_in(mmio_write_data[7:0]),
        .tx_start(uart_cs && mmio_write_req && (mem_alu_result == 16'hFF10)),
        .tx_serial_out(uart_tx_out),
        .tx_busy(uart_tx_busy)
    );

    // --- UART Receiver ---
    // Note: Parameter is calculated for 50MHz clock (50e6 / 115200 = 434).
    uart_rx #( .CLKS_PER_BIT(434) ) uart_rx_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .rx_serial_in(uart_rx_in),
        .rx_data_out(uart_rx_data),
        .rx_data_valid(uart_rx_data_valid)
    );

    // --- MMIO Read Data Mux ---
    // This mux combines read data from various peripherals back to the CPU.
    always_comb begin
        mmio_read_data = 16'h0000;
        if (uart_cs) begin
            case(mem_alu_result)
                16'hFF10: mmio_read_data = {15'b0, uart_tx_busy};       // TX Status
                16'hFF11: mmio_read_data = {15'b0, uart_rx_data_valid}; // RX Status
                16'hFF12: mmio_read_data = {8'b0, uart_rx_data};      // RX Data
                default: mmio_read_data = 16'h0000;
            endcase
        end
    end


    // --- Memory Arbiter for ROMs and Cache ---
    logic [15:0] text_rom_data_out;
    logic [15:0] data_rom_data_out;
    logic [15:0] data_from_mem_system;
    
    // --- Access logic: determine if IF or MEM stage is accessing ROM or Cache ---
    logic if_access_is_text_rom;
    logic mem_access_is_text_rom;
    logic mem_access_is_data_rom;

    // An access is for the text ROM if the physical address is in the first 8KB (0x000000-0x001FFF).
    assign if_access_is_text_rom = (if_phys_addr[23:13] == 0);
    assign mem_access_is_text_rom = (phys_addr[23:13] == 0);
    
    // An access is for the data ROM if the physical address is in the 0x010000-0x011FFF range (8KB block at 64KB offset).
    assign mem_access_is_data_rom = (phys_addr[23:13] == 11'd16);

    logic mem_access_is_cache_read;
    assign mem_access_is_cache_read = mem_to_cache_read_req && !mem_access_is_text_rom && !mem_access_is_data_rom;
    logic mem_access_is_cache_write;
    assign mem_access_is_cache_write = mem_to_cache_write_req; // Writes never go to ROM

    // --- ROM Arbitration: MEM stage has priority over IF stage for text_rom ---
    logic grant_mem_text_rom, grant_if_text_rom;
    assign grant_mem_text_rom = mem_to_cache_read_req && mem_access_is_text_rom;
    assign grant_if_text_rom = if_read_req && if_access_is_text_rom && !grant_mem_text_rom;
    
    logic grant_mem_data_rom;
    assign grant_mem_data_rom = mem_to_cache_read_req && mem_access_is_data_rom;

    // --- ROM Instantiations ---
    boot_rom text_rom_inst (
        .clk(clk_133),
        .addr(grant_mem_text_rom ? phys_addr[12:1] : if_phys_addr[12:1]),
        .data_out(text_rom_data_out)
    );
    
    data_rom data_rom_inst (
        .clk(clk_133),
        .addr(phys_addr[12:1]), // Only MEM stage accesses data_rom
        .data_out(data_rom_data_out)
    );
    
    // --- Cache Arbitration: MEM stage has priority over IF stage ---
    logic grant_mem_cache, grant_if_cache;
    assign grant_mem_cache = mem_access_is_cache_read || mem_access_is_cache_write;
    assign grant_if_cache = if_read_req && !if_access_is_text_rom && !grant_mem_cache;

    // Mux for L1 Cache inputs
    logic [23:0] arb_addr_to_cache;
    logic        arb_read_req_to_cache;
    assign arb_addr_to_cache = grant_mem_cache ? phys_addr : if_phys_addr;
    assign arb_read_req_to_cache = (grant_mem_cache & mem_access_is_cache_read) | grant_if_cache;
    
    // --- Wait Request & Stall Logic ---
    logic grant_if_text_rom_dly, grant_mem_text_rom_dly, grant_mem_data_rom_dly;
    always_ff @(posedge clk_133 or posedge controller_reset) begin
        if (controller_reset) begin
            grant_if_text_rom_dly  <= 1'b0;
            grant_mem_text_rom_dly <= 1'b0;
            grant_mem_data_rom_dly <= 1'b0;
        end else begin
            grant_if_text_rom_dly  <= grant_if_text_rom;
            grant_mem_text_rom_dly <= grant_mem_text_rom;
            grant_mem_data_rom_dly <= grant_mem_data_rom;
        end
    end
    
    assign if_wait_request = (if_access_is_text_rom && if_read_req && (!grant_if_text_rom || !grant_if_text_rom_dly)) || 
                             (!if_access_is_text_rom && if_read_req && (!grant_if_cache || cache_wait_request));

    assign mem_stall = (grant_mem_cache && cache_wait_request) || 
                       (grant_mem_text_rom && !grant_mem_text_rom_dly) || 
                       (grant_mem_data_rom && !grant_mem_data_rom_dly);

    // --- Data Path Muxing ---
    assign if_read_data = grant_if_text_rom ? text_rom_data_out : cache_read_data;

    always_comb begin
        if (grant_mem_text_rom)
            data_from_mem_system = text_rom_data_out;
        else if (grant_mem_data_rom)
            data_from_mem_system = data_rom_data_out;
        else
            data_from_mem_system = cache_read_data;
    end

    // --- L1 Cache (passthrough to SDRAM controller for now) ---
    /*l1_cache l1_cache_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .cpu_addr(arb_addr_to_cache),
        .cpu_read_req(arb_read_req_to_cache),
        .cpu_write_req(grant_mem & mem_to_cache_write_req),
        .cpu_write_data(mem_to_cache_write_data),
        .cpu_read_data(cache_read_data),
        .cpu_wait_request(cache_wait_request),
        .sdram_addr(cache_to_sdram_addr),
        .sdram_read_req(cache_to_sdram_read_req),
        .sdram_write_req(cache_to_sdram_write_req),
        .sdram_write_data(cache_to_sdram_write_data),
        .sdram_read_data(sdram_to_cache_read_data),
        .sdram_wait_request(sdram_to_cache_wait_request)
    );*/
	 
	 assign cache_to_sdram_addr       = arb_addr_to_cache;
	 assign cache_to_sdram_read_req   = arb_read_req_to_cache;
	 assign cache_to_sdram_write_req  = grant_mem_cache & mem_to_cache_write_req;
	 assign cache_to_sdram_write_data = mem_to_cache_write_data;
	 assign cache_read_data      = sdram_to_cache_read_data;
	 assign cache_wait_request   = sdram_to_cache_wait_request;

    // --- SDRAM Controller ---
    sdram_controller sdram_controller_inst (
        .clk(clk_133),
        .clk_sdram(clk_sdram),
        .reset(controller_reset),
        .addr(cache_to_sdram_addr),
        .read_req(cache_to_sdram_read_req),
        .write_req(cache_to_sdram_write_req),
        .write_data(cache_to_sdram_write_data),
        .read_data(sdram_to_cache_read_data),
        .wait_request(sdram_to_cache_wait_request),
        .sdram_clk(sdram_clk),
        .sdram_cke(sdram_cke),
        .sdram_cs_n(sdram_cs_n),
        .sdram_ras_n(sdram_ras_n),
        .sdram_cas_n(sdram_cas_n),
        .sdram_we_n(sdram_we_n),
		  .sdram_dqm(sdram_dqm),
        .sdram_ba(sdram_ba),
        .sdram_a(sdram_a),
        .sdram_dq(sdram_dq)
    );

    //========================================================================
    //== DEBUG AND STALL LOGIC
    //========================================================================
    logic step_key_pulse;
    logic run_mode;

    debouncer step_key_debouncer (
        .clk(clk_133),
        .reset(controller_reset),
        .noisy_in(~key_in[0]), // Keys are active low
        .edge_out(step_key_pulse)
    );
    
    // RUN/STEP mode is controlled by SW0. OFF=RUN, ON=STEP
    assign run_mode = ~key_in[3];
	 
	 logic [15:0] data;
	 always_comb begin
        // Logic to choose which register index (0-15) to look at
        if (~key_in[2])      data = ex_alu_result; // Show R12
        else if (~key_in[1]) data = if_pc;  // Show R7
        else                 data = id_instr;  // Show R3 (Default)
    end
    
    // The CPU is halted if we are in STEP mode and there is no step pulse
    assign cpu_is_halted = !run_mode && !step_key_pulse;
	 
    display_multiplexer display_mux_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .data_in(data), // Display instruction from ID stage
        .dot_on(4'b0000),   // Dots are off
        .segments(seven_seg_segments),
        .anodes(seven_seg_anodes)
    );
    
    // --- Stall Logic ---
    always_ff @(posedge clk_133 or posedge controller_reset) begin
        if (controller_reset)
            is_halted_reg <= 1'b0;
        else if (ex_halt_request)
            is_halted_reg <= 1'b1;
    end

    assign pipeline_stall = mem_stall | cpu_is_halted | is_halted_reg;

    // A branch taken in EX stage requires flushing IF and ID stages.
    assign branch_taken = branch_taken_from_ex;
    logic final_if_id_flush;
    assign final_if_id_flush = if_id_flush | branch_taken;
    
    assign final_pc_stall    = pc_stall | pipeline_stall | if_wait_request;
    assign final_if_id_stall = if_id_stall | pipeline_stall | if_wait_request;
    assign final_id_ex_stall = pipeline_stall | id_ex_stall;
    assign final_id_ex_flush = (id_ex_flush | branch_taken);

    // --- Writeback Logic ---
    assign wb_wr_data = wb_mem_to_reg ? wb_mem_read_data : wb_alu_result;
    
    
    // --- Hazard Unit ---
    hazard_unit hazard_unit_inst (
        .id_ex_rd_addr(ex_rd_addr),
        .id_ex_reg_write(ex_reg_write),
        .id_ex_mem_read(ex_mem_read),
        .ex_rs_addr(ex_rs_addr),
        .ex_mem_rd_addr(mem_rd_addr),
        .ex_mem_reg_write(mem_reg_write),
		  .ex_mem_mem_read(mem_mem_read),
        .mem_wb_rd_addr(wb_wr_addr),
        .mem_wb_reg_write(wb_reg_write),
        .dec_rs_addr(dec_rs_addr_out),
        .dec_rd_addr(dec_rd_addr_out),
        .illegal_op_exception(dec_illegal_op_exception_out),
        .pc_stall(pc_stall),
        .if_id_stall(if_id_stall),
        .if_id_flush(if_id_flush),
        .id_ex_stall(id_ex_stall),
        .id_ex_flush(id_ex_flush),
		  .alu_done(alu_done),
        .forward_a_sel(forward_a_sel),
        .forward_b_sel(forward_b_sel)
    );
endmodule
