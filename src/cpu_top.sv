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
        pll pll_inst (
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

    // --- Forwarding Unit ---
    logic [1:0] forward_a, forward_b;

    // --- IF/ID Stage ---
    logic [15:0] if_instr_out;
    logic [15:0] if_pc;
    logic [15:0] id_pc;
    logic [15:0] id_instr;

    // --- ID/EX Stage ---
    logic [3:0]  dec_cond_out;
    logic [3:0]  dec_rs_addr_out, dec_rd_addr_out, dec_alu_op_out;
    logic        dec_illegal_op_exception_out;
    logic [15:0] dec_rd_data_a_out, dec_rd_data_b_out;
    logic        dec_reg_write_out, dec_alu_src_out, dec_mem_write_out;
    logic        dec_mem_read_out, dec_mem_to_reg_out;
    logic [3:0]  dec_imm4_shamt_out, dec_imm4_ldi_out, dec_shamt_ldi_out;

    // --- EX Stage ---
    logic [15:0] ex_pc, ex_rd_data_a, ex_rd_data_b, ex_alu_result;
    logic [3:0]  ex_cond, ex_alu_op, ex_rs_addr, ex_rd_addr;
    logic [3:0]  ex_imm4_shamt, ex_imm4_ldi, ex_shamt_ldi;
    logic        ex_alu_src, ex_reg_write, ex_mem_write, ex_mem_read, ex_mem_to_reg;
    logic [15:0] ex_store_data;
    logic [3:0]  ex_flags;
	 
	 logic [1:0] early_fwd_a, early_fwd_b;
    logic [1:0] ex_fwd_a, ex_fwd_b;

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
    
    // --- WB Stage ---
    logic [15:0] wb_mem_read_data, wb_alu_result;
    logic        wb_mem_to_reg;
    logic        wb_reg_write;
    logic [3:0]  wb_wr_addr;
    logic [15:0] wb_wr_data;

    //========================================================================
    //== MODULE INSTANTIATIONS
    //========================================================================

    
    fetch_stage fetch_stage_inst (
        .clk(clk_133),
        .reset(controller_reset),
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
        .dec_illegal_op_exception(dec_illegal_op_exception_out)
    );
	 
	 // ========================================================================
    // == EARLY FORWARDING LOGIC (Moves timing path to Decode Stage)
    // ========================================================================
	 always_comb begin
        // --- Forwarding A (Control for ALU Input A / Rd / Destination-as-Source) ---
        // "forwarded_a" in execute_stage defaults to Rd.
        // We must check if the instructions in MEM or EX write to OUR Rd.
        
        early_fwd_a = 2'b00; // Default: No forwarding

        // Priority 2: Forward from MEM_WB (Instruction 2 cycles ahead)
        // Check against dec_rd_addr_out (Because ALU A is Rd)
        if (mem_reg_write && (mem_rd_addr == dec_rd_addr_out) && (mem_rd_addr != 4'd0))
            early_fwd_a = 2'b10;

        // Priority 1: Forward from EX_MEM (Instruction 1 cycle ahead)
        // Check against dec_rd_addr_out
        if (ex_reg_write && (ex_rd_addr == dec_rd_addr_out) && (ex_rd_addr != 4'd0))
            early_fwd_a = 2'b01;


        // --- Forwarding B (Control for ALU Input B / Rs / Source) ---
        // "forwarded_b" in execute_stage defaults to Rs.
        // We must check if the instructions in MEM or EX write to OUR Rs.

        early_fwd_b = 2'b00; 

        // Priority 2: Forward from MEM_WB
        // Check against dec_rs_addr_out (Because ALU B is Rs)
        if (mem_reg_write && (mem_rd_addr == dec_rs_addr_out) && (mem_rd_addr != 4'd0))
            early_fwd_b = 2'b10;

        // Priority 1: Forward from EX_MEM
        // Check against dec_rs_addr_out
        if (ex_reg_write && (ex_rd_addr == dec_rs_addr_out) && (ex_rd_addr != 4'd0))
            early_fwd_b = 2'b01;
    end

    // --- ID/EX Register ---
    id_ex_reg id_ex_reg_inst (
        .clk(clk_133), .reset(controller_reset), .stall_in(final_id_ex_stall), .flush_in(final_id_ex_flush),
        .cond_in(dec_cond_out),
        .pc_in(id_pc), .rd_data_a_in(dec_rd_data_a_out), .rd_data_b_in(dec_rd_data_b_out),
        .rd_addr_in(dec_rd_addr_out), .rs_addr_in(dec_rs_addr_out),
        .imm4_shamt_in(dec_imm4_shamt_out), .imm4_ldi_in(dec_imm4_ldi_out), .shamt_ldi_in(dec_shamt_ldi_out),
        .alu_op_in(dec_alu_op_out), .alu_src_in(dec_alu_src_out), .reg_write_in(dec_reg_write_out),
        .mem_write_in(dec_mem_write_out), .mem_read_in(dec_mem_read_out), .mem_to_reg_in(dec_mem_to_reg_out),
        .pc_out(ex_pc), .rd_data_a_out(ex_rd_data_a), .rd_data_b_out(ex_rd_data_b),
        .rd_addr_out(ex_rd_addr), .rs_addr_out(ex_rs_addr),
        .imm4_shamt_out(ex_imm4_shamt), .imm4_ldi_out(ex_imm4_ldi), .shamt_ldi_out(ex_shamt_ldi),
        .cond_out(ex_cond),
        .alu_op_out(ex_alu_op), .alu_src_out(ex_alu_src), .reg_write_out(ex_reg_write),
        .mem_write_out(ex_mem_write), .mem_read_out(ex_mem_read), .mem_to_reg_out(ex_mem_to_reg),
		  .forward_a_cmd_in(early_fwd_a), .forward_b_cmd_in(early_fwd_b),
        .forward_a_cmd_out(ex_fwd_a), .forward_b_cmd_out(ex_fwd_b)
    );

    // --- Execute Stage ---
    logic branch_taken_from_ex;
    execute_stage execute_stage_inst (
	     .clk(clk_133),
		  .reset(controller_reset),
        .forward_a_in(ex_fwd_a),
        .forward_b_in(ex_fwd_b),
        .ex_mem_alu_result_in(mem_alu_result),
        .mem_wb_write_data_in(wb_wr_data),
        .flags_from_mem_in(mem_flags),
        .pc_in(ex_pc), .rd_data_a_in(ex_rd_data_a), .rd_data_b_in(ex_rd_data_b),
        .imm4_shamt_in(ex_imm4_shamt), .imm4_ldi_in(ex_imm4_ldi), .shamt_ldi_in(ex_shamt_ldi),
        .cond_in(ex_cond),
        .alu_op_in(ex_alu_op), .alu_src_in(ex_alu_src),
        .reg_write_in(ex_reg_write), .mem_write_in(ex_mem_write), .mem_read_in(ex_mem_read), .mem_to_reg_in(ex_mem_to_reg),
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
        .mem_write_in(mem_mem_write), .mem_read_in(mem_mem_read),
        .alu_result_in(mem_alu_result), .store_data_in(mem_store_data),
        .cache_read_data_in(cache_read_data),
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

    // --- LED Register ---
    always_ff @(posedge clk_133 or posedge controller_reset) begin
        if (controller_reset)
            leds_reg <= 4'b1111; // Default to HIGH (OFF) for active-low LEDs.
        else if (leds_cs && mmio_write_req)
            leds_reg <= mmio_write_data[3:0];
    end
    assign leds[3:0] = ~leds_reg[3:0];
	 //assign leds = ~ex_flags;

    // --- UART Transmitter ---
    // Note: Parameter is calculated for 133MHz clock (133e6 / 115200 = 1154).
    uart_tx #( .CLKS_PER_BIT(1154) ) uart_tx_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .tx_data_in(mmio_write_data[7:0]),
        .tx_start(uart_cs && mmio_write_req && (mem_alu_result == 16'hFF10)),
        .tx_serial_out(uart_tx_out),
        .tx_busy(uart_tx_busy)
    );

    // --- UART Receiver ---
    // Note: Parameter is calculated for 133MHz clock (133e6 / 115200 = 1154).
    uart_rx #( .CLKS_PER_BIT(1154) ) uart_rx_inst (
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


    // --- Boot ROM and Instruction Memory Arbiter ---
    logic [15:0] boot_rom_data_out;
    logic boot_rom_addr_sel;
    
    // Boot ROM is mapped to 0x000000 - 0x0000FF
    assign boot_rom_addr_sel = (if_phys_addr[23:8] == 16'h00);

    boot_rom boot_rom_inst (
        .addr(if_phys_addr[7:0]),
        .data_out(boot_rom_data_out)
    );

    // Mux for instruction data from either boot ROM or L1 cache
    //assign if_read_data = boot_rom_addr_sel ? boot_rom_data_out : cache_read_data;
	 always_comb begin
		if (boot_rom_addr_sel) begin
			if_read_data = boot_rom_data_out;
		end else if (grant_if) begin
			if_read_data = cache_read_data;
		end else begin
			if_read_data = 16'h0100;
		end
	end

    // --- L1 Cache Arbiter (IF vs MEM) ---
    logic mem_access, if_access_to_cache;
    logic grant_mem, grant_if;
    logic [23:0] arb_addr_to_cache;
    logic        arb_read_req_to_cache;

    assign mem_access = mem_to_cache_read_req || mem_to_cache_write_req;
    // IF only accesses cache if address is not in boot ROM range
    assign if_access_to_cache = if_read_req && !boot_rom_addr_sel;
    
    // Simple static priority: MEM stage wins over IF stage
    assign grant_mem = mem_access;
    assign grant_if = if_access_to_cache && !grant_mem;

    // Mux for L1 Cache inputs
    assign arb_addr_to_cache = grant_mem ? phys_addr : if_phys_addr;
    assign arb_read_req_to_cache = (grant_mem & mem_to_cache_read_req) | grant_if;
    
    // Wait request for IF stage
    // Stall IF if it wants to access cache but lost arbitration or cache is busy.
    // Boot ROM is combinational (no wait).
    assign if_wait_request = if_access_to_cache && (!grant_if || cache_wait_request);

    // --- L1 Cache ---
    l1_cache l1_cache_inst (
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
    );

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
    
    // The CPU is halted if we are in STEP mode and there is no step pulse
    assign cpu_is_halted = !run_mode && !step_key_pulse;
	 
	 logic [15:0] data;
	 always_comb begin
	     // Default view: instruction in Decode stage.
	     data = id_instr;

		if(~key_in[2]) begin
			// KEY2: Show forwarding commands and operand addresses for the instruction in the EX stage.
			// Format on 7-seg: {fwd_a, fwd_b, Rd, Rs} e.g. 10 01 C 7 -> fwd_a=2, fwd_b=1, Rd=R12, Rs=R7
			data = {ex_fwd_a, ex_fwd_b, ex_rd_addr, ex_rs_addr};
		end else if(~key_in[1]) begin
			// KEY1: Show forwarding commands being generated for the instruction in the ID stage.
			// Format on 7-seg: {0, early_a, early_b, Rd, Rs} e.g. 0 10 01 C 7 -> fwd_a=2, fwd_b=1, Rd=R12, Rs=R7
			data = {4'b0, early_fwd_a, early_fwd_b, dec_rd_addr_out, dec_rs_addr_out};
		end
	 end
	 
    display_multiplexer display_mux_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .data_in(data), // Display instruction from ID stage
        .dot_on(4'b0000),   // Dots are off
        .segments(seven_seg_segments),
        .anodes(seven_seg_anodes)
    );
    
    // --- Stall Logic ---
    assign mem_stall = mem_access && cache_wait_request;
    assign pipeline_stall = mem_stall | cpu_is_halted;

    // A branch taken in EX stage requires flushing IF and ID stages.
    assign branch_taken = branch_taken_from_ex;
    logic final_if_id_flush;
    assign final_if_id_flush = if_id_flush | branch_taken;
    
    assign final_pc_stall    = pc_stall | pipeline_stall;
    assign final_if_id_stall = if_id_stall | pipeline_stall;
    assign final_id_ex_stall = pipeline_stall | id_ex_stall;
    assign final_id_ex_flush = (id_ex_flush | branch_taken) & !pipeline_stall;

    // --- Writeback Logic ---
    assign wb_wr_data = wb_mem_to_reg ? wb_mem_read_data : wb_alu_result;
    
    
    // --- Hazard Unit ---
    hazard_unit hazard_unit_inst (
        .id_ex_mem_read(ex_mem_read),
        .id_ex_rd_addr(ex_rd_addr),
        .dec_rs_addr(dec_rs_addr_out),
        .dec_rd_addr(dec_rd_addr_out),
        .illegal_op_exception(dec_illegal_op_exception_out),
        .pc_stall(pc_stall),
        .if_id_stall(if_id_stall),
        .if_id_flush(if_id_flush),
        .id_ex_stall(id_ex_stall),
        .id_ex_flush(id_ex_flush),
		  .alu_done(alu_done)
    );
endmodule
