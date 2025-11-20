`timescale 1ns / 1ps

// Decodes a 16-bit logical address to generate chip selects for MMIO peripherals.
module mmio_decoder (
    input  logic [15:0] addr,

    // Chip select outputs for each peripheral block
    output logic        leds_cs,
    output logic        keys_cs,
    output logic        switches_cs,
    output logic        buzzer_cs,
    output logic        uart_cs,
    output logic        seven_seg_cs,
    output logic        ps2_cs,
    output logic        segment_regs_cs
);
    
    always_comb begin
        leds_cs         = (addr == 16'hFF00);
        keys_cs         = (addr == 16'hFF01);
        switches_cs     = (addr == 16'hFF02);
        buzzer_cs       = (addr == 16'hFF03);
        uart_cs         = (addr >= 16'hFF10 && addr <= 16'hFF1F);
        seven_seg_cs    = (addr >= 16'hFF20 && addr <= 16'hFF2F);
        ps2_cs          = (addr >= 16'hFF30 && addr <= 16'hFF3F);
        segment_regs_cs = (addr >= 16'hFFF0 && addr <= 16'hFFF1);
    end

endmodule
