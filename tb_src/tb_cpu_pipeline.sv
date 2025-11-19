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
        .ex_rd_addr(ex_rd_addr_out)
    );

    // Clock generator
    always #5 clk = ~clk;

    initial begin
        $display("--- Starting CPU Pipeline Testbench ---");
        clk = 0;
        reset = 1;
        #10;
        reset = 0;
        #10;
        
        $display("Time: %0t ns", $time);
        $display("IF PC: 0x%h", if_pc_out);
        $display("ID PC: 0x%h, ID INSTR: 0x%h", id_pc_out, id_instr_out);
        #10;
        
        $display("\nTime: %0t ns", $time);
        $display("IF PC: 0x%h", if_pc_out);
        $display("ID PC: 0x%h, ID INSTR: 0x%h (LDI R1, 0xA, 0)", id_pc_out, id_instr_out);
        $display("  -> Decoded: ALUOp=%h, RegWrite=%b, Rd=%d", id_alu_op_out, id_reg_write_out, id_rd_addr_out);
        #10;
        
        $display("\nTime: %0t ns", $time);
        $display("IF PC: 0x%h", if_pc_out);
        $display("ID PC: 0x%h, ID INSTR: 0x%h (LDI R2, 0xB, 0)", id_pc_out, id_instr_out);
        $display("  -> Decoded: ALUOp=%h, RegWrite=%b, Rd=%d", id_alu_op_out, id_reg_write_out, id_rd_addr_out);
        #10;
        
        $display("\nTime: %0t ns", $time);
        $display("IF PC: 0x%h", if_pc_out);
        $display("ID PC: 0x%h, ID INSTR: 0x%h (ADDAL R1, R2)", id_pc_out, id_instr_out);
        $display("  -> Decoded: ALUOp=%h, RegWrite=%b, Rd=%d, Rs=%d", id_alu_op_out, id_reg_write_out, id_rd_addr_out, id_rs_addr_out);
        $display("EX Stage: ALU Result=0x%h, Rd=%d", ex_alu_result_out, ex_rd_addr_out);
        #10;
        
        $display("\nTime: %0t ns", $time);
        $display("IF PC: 0x%h", if_pc_out);
        $display("ID PC: 0x%h, ID INSTR: 0x%h (HLT)", id_pc_out, id_instr_out);
        $display("EX Stage: ALU Result=0x%h (from ADD), Rd=%d", ex_alu_result_out, ex_rd_addr_out);
        #10;

        $display("\n--- Testbench Finished ---");
        $finish;
    end

endmodule
