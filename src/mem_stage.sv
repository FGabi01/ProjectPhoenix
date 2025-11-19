`timescale 1ns / 1ps

module mem_stage (
    input  logic        clk,
    input  logic        reset,

    // Inputs from EX/MEM Register
    input  logic        mem_write_in,
    input  logic        mem_read_in,
    input  logic [15:0] alu_result_in, // Memory address
    input  logic [15:0] store_data_in,
    
    // Interface to L1 Cache
    input  logic [15:0] cache_read_data_in,
    output logic [23:0] phys_addr_out,
    output logic        cache_read_req_out,
    output logic        cache_write_req_out,
    output logic [15:0] cache_write_data_out,

    // Output to MEM/WB Register
    output logic [15:0] mem_read_data_out
);
    
    // Tie off segment register for now.
    logic [7:0] ds_reg = 8'h00; 
    
    // Physical address calculation
    assign phys_addr_out = {ds_reg, alu_result_in};
    
    // Cache requests are simply the mem read/write control signals
    assign cache_read_req_out = mem_read_in;
    assign cache_write_req_out = mem_write_in;
    assign cache_write_data_out = store_data_in;

    // Data read from memory comes from the cache
    assign mem_read_data_out = cache_read_data_in;
    
endmodule
