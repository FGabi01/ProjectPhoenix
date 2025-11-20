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
    wire        pc_stall_out, if_id_stall_out, if_id_flush_out, id_ex_flush_out;

    // SDRAM physical interface wires (not used in this test)
    wire        sdram_clk, sdram_cke, sdram_cs_n, sdram_ras_n, sdram_cas_n, sdram_we_n;
    wire [1:0]  sdram_ba;
    wire [11:0] sdram_a;
    wire [15:0] sdram_dq;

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
        .if_id_flush_out(if_id_flush_out),
        .id_ex_flush_out(id_ex_flush_out),
        // Connect SDRAM physical pins
        .sdram_clk(sdram_clk),
        .sdram_cke(sdram_cke),
        .sdram_cs_n(sdram_cs_n),
        .sdram_ras_n(sdram_ras_n),
        .sdram_cas_n(sdram_cas_n),
        .sdram_we_n(sdram_we_n),
        .sdram_ba(sdram_ba),
        .sdram_a(sdram_a),
        .sdram_dq(sdram_dq)
    );

    // Instantiate the SDRAM model to respond to controller requests
    sdram_model sdram_model_inst (
        .clk(sdram_clk),
        .cke(sdram_cke),
        .cs_n(sdram_cs_n),
        .ras_n(sdram_ras_n),
        .cas_n(sdram_cas_n),
        .we_n(sdram_we_n),
        .ba(sdram_ba),
        .a(sdram_a),
        .dq(sdram_dq)
    );

    // Clock generator
    always #5 clk = ~clk;

    initial begin
        $display("--- Starting CPU Pipeline Testbench ---");
        clk = 0;
        reset = 1;
        #7; // De-assert reset between clock edges for stability
        reset = 0;
        
        // Wait for the illegal instruction at address 0x01 to reach the decode stage.
        // This happens when the PC in the decode stage (id_pc_out) is 0x01.
        wait (id_pc_out == 16'h0001);
        @(posedge clk);
        
        $display("\nChecking flush signals at t=%0t ps...", $time);
        if (if_id_flush_out && id_ex_flush_out) begin
            $display("[SUCCESS] Flush signals correctly asserted on exception.");
        end else begin
            $display("[FAILURE] Flush signals not asserted. if_id_flush=%b, id_ex_flush=%b",
                     if_id_flush_out, id_ex_flush_out);
        end

        // On the next cycle, the PC should have jumped to the exception vector.
        @(posedge clk);
        $display("\nChecking PC jump at t=%0t ps...", $time);
        if (if_pc_out == 16'hFFFE) begin
            $display("[SUCCESS] Test Passed: PC jumped to exception vector 0xFFFE.");
        end else begin
            $display("[FAILURE] Test Failed: Expected PC to be 0xFFFE, but got 0x%h.", if_pc_out);
        end
        
        $display("\n--- Testbench Finished ---");
        $finish;
    end

endmodule
