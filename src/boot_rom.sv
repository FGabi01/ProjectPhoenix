// 256 x 16-bit Read-Only Memory for boot instructions.
// This basic bootloader contains only NOP instructions (16'h0000).

module boot_rom (
    input  logic [7:0] addr,
    output logic [15:0] data_out
);

    always_comb begin
        // Test program:
        // 1. Write 0x000A to LED register at 0xFF00.
        // 2. Write 0x0040 ('@') to UART TX register at 0xFF10.
        // 3. Halt.
        case (addr)
            8'h00: data_out = 16'hF1FC; // LDI R1, 0xF, shamt=12 ; R1 = 0xF000
            8'h01: data_out = 16'hF2F8; // LDI R2, 0xF, shamt=8  ; R2 = 0x0F00
            8'h02: data_out = 16'h9E12; // OR R1, R1, R2       ; R1 = 0xFF00 (LED address)
            8'h03: data_out = 16'hF2A0; // LDI R2, 0xA, shamt=0  ; R2 = 0x000A (LED data)
            8'h04: data_out = 16'h3E21; // STR R2, [R1]        ; Write to LEDs
            8'h05: data_out = 16'hF214; // LDI R2, 0x1, shamt=4  ; R2 = 0x0010
            8'h06: data_out = 16'h9E12; // OR R1, R1, R2       ; R1 = 0xFF10 (UART address)
            8'h07: data_out = 16'hF244; // LDI R2, 0x4, shamt=4  ; R2 = 0x0040 ('@')
            8'h08: data_out = 16'h3E21; // STR R2, [R1]        ; Write to UART
            8'h09: data_out = 16'h0E00; // HLTAL
            default: data_out = 16'h0E00; // HLTAL
        endcase
    end

endmodule
