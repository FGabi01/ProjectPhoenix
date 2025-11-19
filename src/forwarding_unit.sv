`timescale 1ns / 1ps

module forwarding_unit (
    // Inputs from later pipeline stages
    input  logic        ex_mem_reg_write,
    input  logic [3:0]  ex_mem_rd_addr,
    input  logic        mem_wb_reg_write,
    input  logic [3:0]  mem_wb_rd_addr,
    
    // Inputs from ID/EX register (source registers for current instruction)
    input  logic [3:0]  id_ex_rs_addr,
    input  logic [3:0]  id_ex_rd_addr,

    // Outputs to control muxes in Execute stage
    output logic [1:0]  forward_a,
    output logic [1:0]  forward_b
);

    // Forwarding logic for ALU Operand A (which comes from Rd)
    always_comb begin
        if (ex_mem_reg_write && (ex_mem_rd_addr != 4'b0) && (ex_mem_rd_addr == id_ex_rd_addr))
            forward_a = 2'b01; // Forward from EX/MEM stage
        else if (mem_wb_reg_write && (mem_wb_rd_addr != 4'b0) && (mem_wb_rd_addr == id_ex_rd_addr))
            forward_a = 2'b10; // Forward from MEM/WB stage
        else
            forward_a = 2'b00; // No forwarding
    end
    
    // Forwarding logic for ALU Operand B (which comes from Rs)
    always_comb begin
        if (ex_mem_reg_write && (ex_mem_rd_addr != 4'b0) && (ex_mem_rd_addr == id_ex_rs_addr))
            forward_b = 2'b01; // Forward from EX/MEM stage
        else if (mem_wb_reg_write && (mem_wb_rd_addr != 4'b0) && (mem_wb_rd_addr == id_ex_rs_addr))
            forward_b = 2'b10; // Forward from MEM/WB stage
        else
            forward_b = 2'b00; // No forwarding
    end

endmodule
