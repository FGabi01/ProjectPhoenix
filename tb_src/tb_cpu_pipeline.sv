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

    // Clock generator
    always #5 clk = ~clk;

    initial begin
        $display("--- Starting CPU Pipeline Testbench ---");
        clk = 0;
        reset = 1;
        #7; // De-assert reset between clock edges for stability
        reset = 0;
        
        // The ADD instruction reaches the Writeback stage during cycle 7.
        // We advance to the middle of that cycle to check the WB signals.
        repeat (6) @(posedge clk); // Advances to t=70ns (start of cycle 7)
        @(negedge clk);            // Advances to t=75ns (middle of cycle 7)
        
        $display("\nChecking results at t=%0t ps...", $time);
        if (wb_reg_write_out && (wb_rd_addr_out == 4'd1) && (wb_wr_data_out == 16'd15)) begin
            $display("[SUCCESS] Test Passed: ADD instruction correctly wrote 15 to R1.");
        end else begin
            $display("[FAILURE] Test Failed: Expected R1 to be written with 15.");
            $display("          Got: Addr=%d, Data=%d (0x%h), WriteEnable=%b",
                     wb_rd_addr_out, wb_wr_data_out, wb_wr_data_out, wb_reg_write_out);
        end
        
        $display("\n--- Testbench Finished ---");
        $finish;
    end

endmodule
