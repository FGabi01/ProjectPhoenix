`timescale 1ns / 1ps

module tb_decoder;

    // Inputs
    reg  [15:0] instr_in;
    reg  [3:0]  flags_in;

    // Outputs
    wire [3:0]  alu_op_out;
    wire        alu_src_out;
    wire        reg_write_out;
    wire        mem_write_out;
    wire        mem_read_out;
    wire        mem_to_reg_out;
    wire        branch_out;
    wire [3:0]  rd_addr_out;
    wire [3:0]  rs_addr_out;
    wire [3:0]  imm4_shamt_out;
    wire [3:0]  imm4_ldi_out;
    wire [3:0]  shamt_ldi_out;

    // Instantiate DUT
    decoder dut (
        .instr(instr_in),
        .flags(flags_in),
        .alu_op(alu_op_out),
        .alu_src(alu_src_out),
        .reg_write(reg_write_out),
        .mem_write(mem_write_out),
        .mem_read(mem_read_out),
        .mem_to_reg(mem_to_reg_out),
        .branch(branch_out),
        .rd_addr(rd_addr_out),
        .rs_addr(rs_addr_out),
        .imm4_shamt(imm4_shamt_out),
        .imm4_ldi(imm4_ldi_out),
        .shamt_ldi(shamt_ldi_out)
    );

    initial begin
        $display("--- Starting Decoder Testbench ---");
        
        // Test 1: ADDEQ R7, R1 with Z=1 (should execute)
        instr_in = 16'h4071; // opcode=4(ADD), cond=0(EQ), rd=7, rs=1
        flags_in = 4'b0001;  // {V,C,N,Z} = {0,0,0,1}
        #10;
        $display("\nTest 1 (ADDEQ, Z=1): RegWrite=%b, ALUOp=%h", reg_write_out, alu_op_out);

        // Test 2: SUBNE R3, R2 with Z=1 (should not execute)
        instr_in = 16'h5132; // opcode=5(SUB), cond=1(NE), rd=3, rs=2
        // flags_in is still 4'b0001 (Z=1). NE is false.
        #10;
        $display("Test 2 (SUBNE, Z=1): RegWrite=%b, ALUOp=%h", reg_write_out, alu_op_out);

        // Test 3: LDRAL R5, R4
        instr_in = 16'h2E54; // opcode=2(LDR), cond=E(AL), rd=5, rs=4
        flags_in = 4'b0000;
        #10;
        $display("Test 3 (LDRAL): RegWrite=%b, MemRead=%b, MemToReg=%b, Rd=%d, Rs=%d", 
                 reg_write_out, mem_read_out, mem_to_reg_out, rd_addr_out, rs_addr_out);

        // Test 4: LDI R9, 0xA, 4
        instr_in = 16'hF9A4; // opcode=F(LDI), rd=9, imm=A, shamt=4
        flags_in = 4'b0000;
        #10;
        $display("Test 4 (LDI): RegWrite=%b, ALUSrc=%b, ALUOp=%h, Rd=%d, Imm4=%h, Shamt=%h",
                 reg_write_out, alu_src_out, alu_op_out, rd_addr_out, imm4_ldi_out, shamt_ldi_out);

        // Test 5: BGE R5, with N=V (should branch)
        instr_in = 16'hE250; // opcode=E(B), cond=2(GE), rs=5
        flags_in = 4'b1010;  // {V,C,N,Z} = {1,0,1,0} (N=1, V=1 -> GE is true)
        #10;
        $display("Test 5 (BGE, N=V): Branch=%b, Rs(offset)=%d", branch_out, rs_addr_out);

        // Test 6: BGE R5, with N!=V (should not branch)
        flags_in = 4'b0010;  // {V,C,N,Z} = {0,0,1,0} (N=1, V=0 -> GE is false)
        #10;
        $display("Test 6 (BGE, N!=V): Branch=%b", branch_out);

        $display("\n--- Testbench Finished ---");
        $finish;
    end
endmodule
