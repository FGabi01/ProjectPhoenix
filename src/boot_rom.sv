// 256 x 16-bit Read-Only Memory for boot instructions.
// This basic bootloader contains only NOP instructions (16'h0000).

module boot_rom (
    input  logic [7:0] addr,
    output logic [15:0] data_out
);

    always_comb begin
        case (addr)
            // A real bootloader would have a sequence of instructions here.
            // For now, we just provide NOPs for all addresses.
            default: data_out = 16'h0000;
        endcase
    end

endmodule
