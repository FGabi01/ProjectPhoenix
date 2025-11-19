`timescale 1ns / 1ps

module ram_internal (
    input  logic        clk,
    
    // Write port
    input  logic        we,
    input  logic [11:0] addr_in,
    input  logic [15:0] data_in,
    
    // Read port
    output logic [15:0] data_out
);
    // 4K words of internal RAM (8KB)
    logic [15:0] mem [4095:0];

    // Asynchronous read
    assign data_out = mem[addr_in];
    
    // Synchronous write
    always_ff @(posedge clk) begin
        if (we) begin
            mem[addr_in] <= data_in;
        end
    end
endmodule
