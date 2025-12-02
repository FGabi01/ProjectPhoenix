`timescale 1ns / 1ps

module ex_mem_reg (
    input  logic        clk,
    input  logic        reset,
    input  logic        stall_in,

    // Control Signals In
    input  logic        reg_write_in,
    input  logic        mem_write_in,
    input  logic        mem_read_in,
    input  logic        mem_to_reg_in,

    // Data In
    input  logic [15:0] alu_result_in,
    input  logic [3:0]  flags_in,
    input  logic [15:0] store_data_in,
    input  logic [3:0]  rd_addr_in,

    // Control Signals Out
    output logic        reg_write_out,
    output logic        mem_write_out,
    output logic        mem_read_out,
    output logic        mem_to_reg_out,

    // Data Out
    output logic [15:0] alu_result_out,
    output logic [3:0]  flags_out,
    output logic [15:0] store_data_out,
    output logic [3:0]  rd_addr_out
);
    
    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            reg_write_out  <= 1'b0;
            mem_write_out  <= 1'b0;
            mem_read_out   <= 1'b0;
            mem_to_reg_out <= 1'b0;
            
            alu_result_out <= 16'b0;
            flags_out      <= 4'b0;
            store_data_out <= 16'b0;
            rd_addr_out    <= 4'b0;
        end else if (!stall_in) begin
            reg_write_out  <= reg_write_in;
            mem_write_out  <= mem_write_in;
            mem_read_out   <= mem_read_in;
            mem_to_reg_out <= mem_to_reg_in;
            
            alu_result_out <= alu_result_in;
            flags_out      <= flags_in;
            store_data_out <= store_data_in;
            rd_addr_out    <= rd_addr_in;
        end
    end

endmodule
