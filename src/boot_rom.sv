// 256 x 16-bit Read-Only Memory for boot instructions.
// This basic bootloader contains only NOP instructions (16'h0000).

module boot_rom (
    input  logic [7:0] addr,
    output logic [15:0] data_out
);

    always_comb begin
        // Test program for new LDI (load-and-add) behavior.
        // 1. Write 0x000A to 4-bit LED register at 0xFF00.
        // 2. Write 0x0040 ('@') to UART TX register at 0xFF10.
        // 3. Halt.
        case (addr)
            // Load address 0xFF00 into R1
            8'h00: data_out = 16'hAE11; // XORAL R1, R1          ; R1 = 0
            8'h01: data_out = 16'hF1FC; // LDI R1, 0xF, shamt=12 ; R1 = 0x0000 + 0xF000 = 0xF000
            8'h02: data_out = 16'hF1F8; // LDI R1, 0xF, shamt=8  ; R1 = 0xF000 + 0x0F00 = 0xFF00
            // Load data 0x000A into R2 and write to LEDs
            8'h03: data_out = 16'hAE22; // XORAL R2, R2          ; R2 = 0
            8'h04: data_out = 16'hF2A0; // LDI R2, 0xA, shamt=0  ; R2 = 0x0000 + 0x000A = 0x000A
            8'h05: data_out = 16'h3E12; // STR R2, [R1]          ; Write to LEDs
            // Load address 0xFF10 into R1
            8'h06: data_out = 16'hF114; // LDI R1, 0x1, shamt=4  ; R1 = 0xFF00 + 0x0010 = 0xFF10
            // Load data 0x0040 into R2 and write to UART
            8'h07: data_out = 16'hAE22; // XORAL R2, R2          ; R2 = 0
            8'h08: data_out = 16'hF2A0; // LDI R2, 0x4, shamt=4  ; R2 = 0x0000 + 0x0040 = 0x0040
            8'h09: data_out = 16'h3E12; // STR R2, [R1]          ; Write to UART
				8'h0A: data_out = 16'hAE11; // XORAL R1, R1
				8'h0B: data_out = 16'hEE10; // B R1
            default: data_out = 16'h0000; // HLTAL
        endcase
    end

endmodule
