`timescale 1ns / 1ps

module mem_stage (
    input  logic        clk,
    input  logic        reset,

    // Inputs from EX/MEM Register
    input  logic        mem_write_in,
    input  logic        mem_read_in,
    input  logic [15:0] alu_result_in, // Memory address
    input  logic [15:0] store_data_in,
    
    // Output to MEM/WB Register
    output logic [15:0] mem_read_data_out
);

    // For now, we only have internal RAM.
    // In the future, a bus/interconnect would go here.
    
    // Tie off segment register for now.
    logic [7:0] ds_reg = 8'h00; 
    
    // For internal RAM, we only use the lower 12 bits of the address.
    logic is_internal_ram;
    assign is_internal_ram = (alu_result_in < 16'h1000);

    ram_internal ram_inst (
        .clk(clk),
        .we(mem_write_in && is_internal_ram),
        .addr_in(alu_result_in[11:0]),
        .data_in(store_data_in),
        .data_out(mem_read_data_out)
    );
    
endmodule
