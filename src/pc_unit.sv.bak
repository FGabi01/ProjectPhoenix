`timescale 1ns / 1ps

module pc_unit (
    input  logic        clk,
    input  logic        reset,
    
    // Control signals
    input  logic        branch_taken, // From decoder (branch & cond_met)
    input  logic        pc_stall,     // From hazard unit
    input  logic        exception_taken,
    
    // Data inputs
    input  logic [15:0] branch_offset, // From register file (Rs)
    input  logic [15:0] exception_vector,
    input  logic [7:0]  cs,            // From segment registers
    
    // Outputs
    output logic [15:0] pc_out,         // Current logical PC
    output logic [23:0] physical_pc_out // Physical address for instr mem
);

    logic [15:0] pc_reg;

    always_ff @(posedge clk or posedge reset) begin
        if (reset) begin
            pc_reg <= 16'h0000;
        end else if (exception_taken) begin
            pc_reg <= exception_vector;
        end else if (!pc_stall) begin
            if (branch_taken) begin
                pc_reg <= pc_reg + 1 + branch_offset;
            end else begin
                pc_reg <= pc_reg + 1;
            end
        end
    end

    assign pc_out = pc_reg;
    assign physical_pc_out = {cs, pc_reg};

endmodule
