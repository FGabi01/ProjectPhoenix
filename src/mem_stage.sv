`timescale 1ns / 1ps

module mem_stage (
    input  logic        clk,
    input  logic        reset,

    // Inputs from EX/MEM Register
    input  logic        mem_write_in,
    input  logic        mem_read_in,
    input  logic [15:0] alu_result_in, // Logical memory address
    input  logic [15:0] store_data_in,
    
    // --- Interface to L1 Cache / MMIO ---
    input  logic [15:0] cache_read_data_in,
    input  logic [15:0] mmio_read_data_in,

    // To Cache
    output logic [23:0] phys_addr_out,
    output logic        cache_read_req_out,
    output logic        cache_write_req_out,
    output logic [15:0] cache_write_data_out,

    // To MMIO peripherals
    output logic        mmio_write_req_out,
    output logic [15:0] mmio_write_data_out,

    // Output to MEM/WB Register
    output logic [15:0] mem_read_data_out
);
    
    // --- MMIO vs. Memory Logic ---
    logic is_mmio_access;
    assign is_mmio_access = (alu_result_in[15:8] == 8'hFF);
    
    // Tie off segment register for now.
    logic [7:0] ds_reg = 8'h00; 
    
    // Physical address calculation (only for cache)
    assign phys_addr_out = {ds_reg, alu_result_in};
    
    // Generate requests to either cache or MMIO, but not both
    assign cache_read_req_out   = mem_read_in & !is_mmio_access;
    assign cache_write_req_out  = mem_write_in & !is_mmio_access;
    assign cache_write_data_out = store_data_in;

    assign mmio_write_req_out   = mem_write_in & is_mmio_access;
    assign mmio_write_data_out  = store_data_in;

    // Select read data from either cache or MMIO
    assign mem_read_data_out = is_mmio_access ? mmio_read_data_in : cache_read_data_in;
    
endmodule
