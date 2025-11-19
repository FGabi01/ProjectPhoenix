`timescale 1ns / 1ps

module segment_regs (
    input  logic        clk,
    input  logic        reset,
    
    // MMIO Write Interface
    input  logic [15:0] mmio_addr,
    input  logic [15:0] mmio_wr_data,
    input  logic        mmio_we,

    // Outputs
    output logic [7:0]  cs,
    output logic [7:0]  ds
);

    // MMIO Addresses for CS and DS registers from ISA spec
    localparam CS_ADDR = 16'hFFF0;
    localparam DS_ADDR = 16'hFFF1;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            cs <= 8'h00;
            ds <= 8'h00;
        end else begin
            if (mmio_we) begin
                if (mmio_addr == CS_ADDR) begin
                    // Only lower 8 bits are used
                    cs <= mmio_wr_data[7:0];
                end
                if (mmio_addr == DS_ADDR) begin
                    // Only lower 8 bits are used
                    ds <= mmio_wr_data[7:0];
                end
            end
        end
    end

endmodule
