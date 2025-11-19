// 256 x 16-bit Read-Only Memory for boot instructions.
// This basic bootloader contains only NOP instructions (16'h0000).

module boot_rom (
    input  logic [7:0] addr,
    output logic [15:0] data_out
);

    always_comb begin
        case (addr)
            8'h00:   data_out = 16'hF150; // LDI R1, 5
            8'h01:   data_out = 16'hF2A0; // LDI R2, 10
            8'h02:   data_out = 16'h4E12; // ADDAL R1, R2 (R1 = 5 + 10)
            8'h03:   data_out = 16'h0000; // HLT
            default: data_out = 16'h0000; // HLT for the rest of memory
        endcase
    end

endmodule
