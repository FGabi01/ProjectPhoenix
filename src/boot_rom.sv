// 256 x 16-bit Read-Only Memory for boot instructions.
// This basic bootloader contains only NOP instructions (16'h0000).

module boot_rom (
    input  logic [7:0] addr,
    output logic [15:0] data_out
);

    always_comb begin
        case (addr)
            // Test program: Cause an illegal instruction exception.
            8'h00: data_out = 16'hF144; // LDI R1, 4, shamt=4 (Valid instruction)
            8'h01: data_out = 16'h7000; // DIVEQ R0, R0 (Now a valid instruction)
            8'h02: data_out = 16'h4E12; // ADDAL R1, R2 (Should be flushed)
            
            // Exception handler at 0xFFFE (masked to 8 bits for boot ROM)
            8'hFE: data_out = 16'h0000; // HLT
            
            default: data_out = 16'h0000; // HLT
        endcase
    end

endmodule
