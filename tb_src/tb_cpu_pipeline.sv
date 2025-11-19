`timescale 1ns / 1ps

module tb_cpu_pipeline;

    // Inputs
    reg clk;
    reg reset;

    // Outputs for monitoring
    wire [15:0] if_pc_out;
    wire [15:0] id_pc_out;
    wire [15:0] id_instr_out;
    wire [3:0]  id_alu_op_out;
    wire        id_reg_write_out;
    wire [3:0]  id_rd_addr_out;
    wire [3:0]  id_rs_addr_out;
    wire [15:0] ex_alu_result_out;
    wire [3:0]  ex_rd_addr_out;
    wire [15:0] wb_wr_data_out;
    wire        wb_reg_write_out;
    wire [3:0]  wb_rd_addr_out;
    wire        pc_stall_out, if_id_stall_out, id_ex_flush_out;

    cpu_top dut (
        .clk(clk),
        .reset(reset),
        .if_pc(if_pc_out),
        .id_pc(id_pc_out),
        .id_instr(id_instr_out),
        .id_alu_op(id_alu_op_out),
        .id_reg_write(id_reg_write_out),
        .id_rd_addr(id_rd_addr_out),
        .id_rs_addr(id_rs_addr_out),
        .ex_alu_result(ex_alu_result_out),
        .ex_rd_addr(ex_rd_addr_out),
        .wb_wr_data_out(wb_wr_data_out),
        .wb_reg_write_out(wb_reg_write_out),
        .wb_rd_addr_out(wb_rd_addr_out),
        .pc_stall_out(pc_stall_out),
        .if_id_stall_out(if_id_stall_out),
        .id_ex_flush_out(id_ex_flush_out)
    );

    // Clock generator
    always #5 clk = ~clk;

    initial begin
        $display("--- Starting CPU Pipeline Testbench ---");
        clk = 0;
        reset = 1;
        #7; // De-assert reset between clock edges for stability
        reset = 0;
        
        // Run for 12 cycles and log pipeline state
        for (integer i=0; i<12; i=i+1) begin
            @(negedge clk);
            $display("-----------------------------------------");
            $display("Cycle %0d @ t=%0t ns", i + 1, $time);
            $display("IF     PC: 0x%h", if_pc_out);
            $display("ID     PC: 0x%h | Instr: 0x%h", id_pc_out, id_instr_out);
            $display("EX     ALU Result: 0x%h | Rd: %d", ex_alu_result_out, ex_rd_addr_out);
            $display("WB     Data: 0x%h (%0d) | Addr: %d | WE: %b",
                     wb_wr_data_out, wb_wr_data_out, wb_rd_addr_out, wb_reg_write_out);
            $display("Stalls: PC=%b, IF/ID=%b | Flush: ID/EX=%b", pc_stall_out, if_id_stall_out, id_ex_flush_out);
        end
        
        $display("-----------------------------------------");
        $display("\n--- Testbench Finished ---");
        $finish;
    end

endmodule
