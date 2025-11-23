`timescale 1ns / 1ps

module hazard_unit (
    // Inputs from ID/EX register
    input  logic [3:0]  id_ex_rd_addr,
    input  logic        id_ex_reg_write,
    input  logic        id_ex_mem_read,  // NEW: Needed for load-use hazard detection
    input  logic [3:0]  ex_rs_addr,      // NEW: Rs addr for instruction in EX stage

    // Inputs from EX/MEM register
    input  logic [3:0]  ex_mem_rd_addr,
    input  logic        ex_mem_reg_write,
	 input  logic        ex_mem_mem_read,
    
    // NEW: Inputs from MEM/WB register for forwarding
    input  logic [3:0]  mem_wb_rd_addr,
    input  logic        mem_wb_reg_write,

    // NEW: Input from ALU (Execute Stage)
    input  logic        alu_done, 

    // Inputs from Decode Stage (current instruction's register addresses)
    input  logic [3:0]  dec_rs_addr,
    input  logic [3:0]  dec_rd_addr,
    input  logic        illegal_op_exception,

    // Outputs to control pipeline
    output logic        pc_stall,
    output logic        if_id_stall,
    output logic        id_ex_stall,
    output logic        if_id_flush,
    output logic        id_ex_flush,
    
    // NEW: Forwarding control outputs
    output logic [1:0]  forward_a_sel,
    output logic [1:0]  forward_b_sel
);

    logic alu_busy;
    logic load_use_hazard;

    // Logic to detect if ALU is still processing (Multi-cycle op)
    assign alu_busy = ~alu_done;

    // --- Forwarding Logic ---
    // This logic determines if the operands for the instruction in the EXECUTE stage
    // need to be forwarded from the MEM or WB stages. It compares the source registers
    // of the EX-stage instruction (ex_rs_addr, id_ex_rd_addr) with the destination
    // registers of the MEM-stage and WB-stage instructions.
    always_comb begin
        // Default: no forwarding
        forward_a_sel = 2'b00;
        forward_b_sel = 2'b00;

        // Forwarding for Rs operand (Port A). Priority to MEM stage over WB.
        if (ex_mem_reg_write && !ex_mem_mem_read && (ex_mem_rd_addr != 4'b0) && (ex_mem_rd_addr == ex_rs_addr)) begin
            forward_a_sel = 2'b01; // Forward from EX/MEM stage
        end else if (mem_wb_reg_write && (mem_wb_rd_addr != 4'b0) && (mem_wb_rd_addr == ex_rs_addr)) begin
            forward_a_sel = 2'b10; // Forward from MEM/WB stage
        end

        // Forwarding for Rd operand (Port B). Priority to MEM stage over WB.
        // For R-type instructions, Rd is a source operand. Its address is id_ex_rd_addr.
        if (ex_mem_reg_write && !ex_mem_mem_read && (ex_mem_rd_addr != 4'b0) && (ex_mem_rd_addr == id_ex_rd_addr)) begin 
            forward_b_sel = 2'b01; // Forward from EX/MEM stage
        end else if (mem_wb_reg_write && (mem_wb_rd_addr != 4'b0) && (mem_wb_rd_addr == id_ex_rd_addr)) begin
            forward_b_sel = 2'b10; // Forward from MEM/WB stage
        end
    end

    // --- Stall Logic for Load-Use Hazard ---
    // A stall is required if an instruction in the ID stage depends on the result of a
    // LDR instruction that is currently in the EX stage. The data will not be available
    // from memory until the end of the MEM stage, so we can't forward it back to EX.
    assign load_use_hazard = id_ex_mem_read &&
                            (((id_ex_rd_addr != 4'b0) && (id_ex_rd_addr == dec_rs_addr)) ||
                             ((id_ex_rd_addr != 4'b0) && (id_ex_rd_addr == dec_rd_addr)));
    
    // --- Control Logic ---

    // Stall the PC and IF/ID stages for a load-use hazard or a busy multi-cycle ALU op.
    assign pc_stall    = (load_use_hazard || alu_busy) && !illegal_op_exception;
    assign if_id_stall = (load_use_hazard || alu_busy) && !illegal_op_exception;

    // Stall ID/EX only for multi-cycle ALU ops to hold the operands.
    assign id_ex_stall = alu_busy;

    // Flush ID/EX to insert a bubble for a load-use hazard.
    // Also flush for illegal opcodes.
    assign id_ex_flush = load_use_hazard || illegal_op_exception;
    
    // Only flush IF/ID for illegal opcodes. Branch flushes are handled in cpu_top.
    assign if_id_flush = illegal_op_exception;

endmodule
