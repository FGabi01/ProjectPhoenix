// 256 x 16-bit Read-Only Memory for boot instructions.
// This basic bootloader contains only NOP instructions (16'h0000).

module boot_rom (
    input  logic [7:0] addr,
    output logic [15:0] data_out
);

    always_comb begin
        case (addr)
            // Test program: Store 0x42 to address 0x1000, then load it back.
            8'h00: data_out = 16'hF144; // LDI R1, 4, shamt=4 (R1 = 0x40)
            8'h01: data_out = 16'hF220; // LDI R2, 2, shamt=0 (R2 = 0x02)
            8'h02: data_out = 16'h4E12; // ADDAL R1, R2      (R1 = 0x42)
            8'h03: data_out = 16'hF31C; // LDI R3, 1, shamt=12 (R3 = 0x1000)
            8'h04: data_out = 16'h3E31; // STRAL R3, R1      (Mem[0x1000] = 0x42)
            8'h05: data_out = 16'h2E43; // LDRAL R4, R3      (R4 = Mem[0x1000])
            default: data_out = 16'h0000; // HLT
        endcase
    end

endmodule
