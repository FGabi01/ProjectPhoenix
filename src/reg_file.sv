`timescale 1ns / 1ps

module reg_file (
    input  logic        clk,
    input  logic        reset,
    
    // Write Port
    input  logic [3:0]  wr_addr,
    input  logic [15:0] wr_data,
    input  logic        we,
    
    // Read Port A
    input  logic [3:0]  rd_addr_a,
    output logic [15:0] rd_data_a,

    // Read Port B
    input  logic [3:0]  rd_addr_b,
    output logic [15:0] rd_data_b,
	 input  logic [3:0]  dread_addr,
    output logic [15:0] dread_data
);

    // 16 general-purpose registers, each 16 bits wide.
    logic [15:0] registers [15:0];

    // Asynchronous Read Logic (Combinatorial)
    // R0 is special: it always reads as zero.
    assign rd_data_a = (rd_addr_a == 4'b0000) ? 16'h0000 : registers[rd_addr_a];
    assign rd_data_b = (rd_addr_b == 4'b0000) ? 16'h0000 : registers[rd_addr_b];
	 assign dread_data = registers[dread_addr];

    // Synchronous Write Logic (Sequential)
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            // On reset, clear all registers.
            for (integer i = 0; i < 16; i = i + 1) begin
                registers[i] <= 16'h0000;
            end
        end else begin
            // On the rising edge of the clock, if write enable is high,
            // update the specified register.
            // Do not allow writing to R0.
            if (we && (wr_addr != 4'b0000)) begin
                registers[wr_addr] <= wr_data;
            end
        end
    end

endmodule
