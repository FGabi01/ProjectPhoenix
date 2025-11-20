`timescale 1ns / 1ps

module cpu_top (
    input  logic clk,
    input  logic reset,
    
    // Outputs for testbench inspection
    output logic [15:0] if_pc,
    output logic [15:0] id_pc,
    output logic [15:0] id_instr,
    output logic [3:0]  id_alu_op,
    output logic        id_reg_write,
    output logic [3:0]  id_rd_addr,
    output logic [3:0]  id_rs_addr,
    output logic [15:0] ex_alu_result,
    output logic [3:0]  ex_rd_addr,
    output logic [15:0] wb_wr_data_out,
    output logic        wb_reg_write_out,
    output logic [3:0]  wb_rd_addr_out,
    // Outputs for hazard unit monitoring
    output logic        pc_stall_out,
    output logic        if_id_stall_out,
    output logic        if_id_flush_out,
    output logic        id_ex_flush_out,

    // SDRAM Physical Interface
    output logic        sdram_clk,
    output logic        sdram_cke,
    output logic        sdram_cs_n,
    output logic        sdram_ras_n,
    output logic        sdram_cas_n,
    output logic        sdram_we_n,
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
        assign controller_reset = reset || !pll_locked;

        // This is the PLL IP core generated from the Quartus IP Catalog.
        // It takes the 50MHz `clk` and produces a 133MHz clock (c0)
        // and a phase-shifted 133MHz clock for the SDRAM (c1).
        pll pll_inst (
            .areset ( reset ),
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
    logic branch_taken = 1'b0;
    logic [15:0] branch_offset = 16'h0000;

    // --- Forwarding Unit ---
    logic [1:0] forward_a, forward_b;

    // --- IF/ID Stage ---
    logic [15:0] if_instr_out;

    // --- ID/EX Stage ---
    logic [3:0]  dec_rs_addr_out, dec_rd_addr_out, dec_alu_op_out;
    logic        dec_illegal_op_exception_out;
    logic [15:0] dec_rd_data_a_out, dec_rd_data_b_out;
    logic        dec_reg_write_out, dec_alu_src_out, dec_mem_write_out;
    logic        dec_mem_read_out, dec_mem_to_reg_out;
    logic [3:0]  dec_imm4_shamt_out, dec_imm4_ldi_out, dec_shamt_ldi_out;

    // --- EX Stage ---
    logic [15:0] ex_pc, ex_rd_data_a, ex_rd_data_b;
    logic [3:0]  ex_alu_op, ex_rs_addr;
    logic [3:0]  ex_imm4_shamt, ex_imm4_ldi, ex_shamt_ldi;
    logic        ex_alu_src, ex_reg_write, ex_mem_write, ex_mem_read, ex_mem_to_reg;
    logic [15:0] ex_store_data;
    logic [3:0]  ex_flags;

    // --- MEM Stage ---
    logic ex_mem_reg_write, ex_mem_mem_write, ex_mem_mem_read, ex_mem_mem_to_reg;
    logic [15:0] mem_alu_result, mem_store_data;
    logic [3:0]  mem_flags, mem_rd_addr;
    logic        mem_reg_write, mem_mem_write, mem_mem_read, mem_mem_to_reg;
    logic [15:0] mem_read_data;

    // --- L1 Cache and Memory Stall ---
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
    logic        final_pc_stall, final_if_id_stall, final_id_ex_flush;
    
    // --- WB Stage ---
    logic [15:0] wb_mem_read_data, wb_alu_result;
    logic        wb_mem_to_reg;
    logic        wb_reg_write;
    logic [3:0]  wb_wr_addr;
    logic [15:0] wb_wr_data;

    //========================================================================
    //== MODULE INSTANTIATIONS
    //========================================================================

    // Hook up hazard unit outputs for testbench monitoring
    assign pc_stall_out = pc_stall;
    assign if_id_stall_out = if_id_stall;
    assign if_id_flush_out = if_id_flush;
    assign id_ex_flush_out = id_ex_flush;
    
    fetch_stage fetch_stage_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .pc_stall(final_pc_stall),
        .branch_taken(branch_taken),
        .branch_offset(branch_offset),
        .exception_taken(dec_illegal_op_exception_out),
        .exception_vector(EXCEPTION_VECTOR),
        .pc_out(if_pc),
        .instr_out(if_instr_out)
    );

    if_id_reg if_id_reg_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .stall_in(final_if_id_stall),
        .flush_in(if_id_flush),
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
    // Hook up decode outputs for inspection
    assign id_alu_op = dec_alu_op_out;
    assign id_reg_write = dec_reg_write_out;
    assign id_rd_addr = dec_rd_addr_out;
    assign id_rs_addr = dec_rs_addr_out;

    // --- ID/EX Register ---
    id_ex_reg id_ex_reg_inst (
        .clk(clk_133), .reset(controller_reset), .stall_in(mem_stall), .flush_in(final_id_ex_flush),
        .pc_in(id_pc), .rd_data_a_in(dec_rd_data_a_out), .rd_data_b_in(dec_rd_data_b_out),
        .rd_addr_in(dec_rd_addr_out), .rs_addr_in(dec_rs_addr_out),
        .imm4_shamt_in(dec_imm4_shamt_out), .imm4_ldi_in(dec_imm4_ldi_out), .shamt_ldi_in(dec_shamt_ldi_out),
        .alu_op_in(dec_alu_op_out), .alu_src_in(dec_alu_src_out), .reg_write_in(dec_reg_write_out),
        .mem_write_in(dec_mem_write_out), .mem_read_in(dec_mem_read_out), .mem_to_reg_in(dec_mem_to_reg_out),
        .pc_out(ex_pc), .rd_data_a_out(ex_rd_data_a), .rd_data_b_out(ex_rd_data_b),
        .rd_addr_out(ex_rd_addr), .rs_addr_out(ex_rs_addr),
        .imm4_shamt_out(ex_imm4_shamt), .imm4_ldi_out(ex_imm4_ldi), .shamt_ldi_out(ex_shamt_ldi),
        .alu_op_out(ex_alu_op), .alu_src_out(ex_alu_src), .reg_write_out(ex_reg_write),
        .mem_write_out(ex_mem_write), .mem_read_out(ex_mem_read), .mem_to_reg_out(ex_mem_to_reg)
    );

    // --- Execute Stage ---
    execute_stage execute_stage_inst (
        .forward_a_in(forward_a),
        .forward_b_in(forward_b),
        .ex_mem_alu_result_in(mem_alu_result),
        .mem_wb_write_data_in(wb_wr_data),
        .pc_in(ex_pc), .rd_data_a_in(ex_rd_data_a), .rd_data_b_in(ex_rd_data_b),
        .rd_addr_in(ex_rd_addr), .imm4_shamt_in(ex_imm4_shamt), .imm4_ldi_in(ex_imm4_ldi), .shamt_ldi_in(ex_shamt_ldi),
        .alu_op_in(ex_alu_op), .alu_src_in(ex_alu_src),
        .reg_write_in(ex_reg_write), .mem_write_in(ex_mem_write), .mem_read_in(ex_mem_read), .mem_to_reg_in(ex_mem_to_reg),
        .alu_result_out(ex_alu_result), .flags_out(ex_flags), .store_data_out(ex_store_data), .rd_addr_out(),
        .reg_write_out(ex_mem_reg_write), .mem_write_out(ex_mem_mem_write), .mem_read_out(ex_mem_mem_read), .mem_to_reg_out(ex_mem_mem_to_reg)
    );

    // --- EX/MEM Register ---
    ex_mem_reg ex_mem_reg_inst (
        .clk(clk_133), .reset(controller_reset), .stall_in(mem_stall),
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
        .phys_addr_out(phys_addr),
        .cache_read_req_out(mem_to_cache_read_req),
        .cache_write_req_out(mem_to_cache_write_req),
        .cache_write_data_out(mem_to_cache_write_data),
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

    // --- L1 Cache ---
    l1_cache l1_cache_inst (
        .clk(clk_133),
        .reset(controller_reset),
        .cpu_addr(phys_addr),
        .cpu_read_req(mem_to_cache_read_req),
        .cpu_write_req(mem_to_cache_write_req),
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
        .sdram_ba(sdram_ba),
        .sdram_a(sdram_a),
        .sdram_dq(sdram_dq)
    );

    // --- Stall Logic ---
    assign mem_stall = cache_wait_request;
    assign final_pc_stall    = pc_stall | mem_stall;
    assign final_if_id_stall = if_id_stall | mem_stall;
    assign final_id_ex_flush = id_ex_flush & !mem_stall;

    // --- Writeback Logic ---
    assign wb_wr_data = wb_mem_to_reg ? wb_mem_read_data : wb_alu_result;
    
    // Hook up outputs for inspection
    assign wb_wr_data_out = wb_wr_data;
    assign wb_reg_write_out = wb_reg_write;
    assign wb_rd_addr_out = wb_wr_addr;
    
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
        .id_ex_flush(id_ex_flush)
    );
    
    // --- Forwarding Unit ---
    forwarding_unit forwarding_unit_inst (
        .ex_mem_reg_write(mem_reg_write),
        .ex_mem_rd_addr(mem_rd_addr),
        .mem_wb_reg_write(wb_reg_write),
        .mem_wb_rd_addr(wb_wr_addr),
        .id_ex_rs_addr(ex_rs_addr),
        .id_ex_rd_addr(ex_rd_addr),
        .forward_a(forward_a),
        .forward_b(forward_b)
    );

endmodule
