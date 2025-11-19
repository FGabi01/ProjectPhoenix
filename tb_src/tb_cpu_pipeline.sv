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
    wire        pc_stall_out, if_id_stall_out, id_ex_flush_out;
    wire [15:0] mem_val_0x10;

    assign mem_val_0x10 = dut.mem_stage_inst.ram_inst.mem[12'h010];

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
        #10;
        reset = 0;
        
        // Run simulation long enough for the hazard to be observable
        repeat(20) begin
            #10;
            $display("\nTime: %0t ns", $time);
            $display("STALL: PC=%b, IF/ID=%b || FLUSH: ID/EX=%b", pc_stall_out, if_id_stall_out, id_ex_flush_out);
            $display("IF PC: 0x%h", if_pc_out);
            $display("ID PC: 0x%h, ID INSTR: 0x%h", id_pc_out, id_instr_out);
            $display("EX Stage: ALU Result=0x%h, Rd=%d", ex_alu_result_out, ex_rd_addr_out);
            $display("WB Stage: Writeback data=0x%h, RegWrite=%b", wb_wr_data_out, wb_reg_write_out);
            $display("MEM[0x10]: 0x%h", mem_val_0x10);
        end
        
        $display("\n--- Testbench Finished ---");
        $finish;
    end

endmodule
