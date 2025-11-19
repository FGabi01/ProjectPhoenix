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
        
        // The ADD instruction result should be in the WB stage on the 7th cycle after reset.
        repeat (7) @(posedge clk);
        
        // We are now at the posedge of the 7th cycle (t=75ns). The ADD result is in the WB stage.
        // Let's wait until the middle of the clock cycle to ensure all signals are stable.
        @(negedge clk);

        $display("\nChecking results at t=%0t ns...", $time);
        if (wb_reg_write_out && (wb_rd_addr_out == 4'd1) && (wb_wr_data_out == 16'd15)) begin
            $display("[SUCCESS] Test Passed: ADD instruction correctly wrote 15 to R1.");
        end else begin
            $display("[FAILURE] Test Failed: Expected R1 to be written with 15.");
            $display("          Got: Addr=%d, Data=%d (0x%h), WriteEnable=%b",
                     wb_rd_addr_out, wb_wr_data_out, wb_wr_data_out, wb_reg_write_out);
        end
        
        // Run for a couple more cycles to ensure no further unexpected behavior.
        repeat(2) @(posedge clk);
        
        $display("\n--- Testbench Finished ---");
        $finish;
    end

endmodule
