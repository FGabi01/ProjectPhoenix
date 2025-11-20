`timescale 1ns / 1ps

module tb_mmio_decoder;

    reg  [15:0] addr;
    wire        leds_cs, keys_cs, switches_cs, buzzer_cs, uart_cs, seven_seg_cs, ps2_cs, segment_regs_cs;

    mmio_decoder dut(.*);

    task check_cs(
        input [15:0] test_addr,
        input        exp_leds, exp_keys, exp_switches, exp_buzzer, 
        input        exp_uart, exp_7seg, exp_ps2, exp_seg_regs
    );
        logic error = 0;
        addr = test_addr;
        #1;
        if (leds_cs !== exp_leds) error = 1;
        if (keys_cs !== exp_keys) error = 1;
        if (switches_cs !== exp_switches) error = 1;
        if (buzzer_cs !== exp_buzzer) error = 1;
        if (uart_cs !== exp_uart) error = 1;
        if (seven_seg_cs !== exp_7seg) error = 1;
        if (ps2_cs !== exp_ps2) error = 1;
        if (segment_regs_cs !== exp_seg_regs) error = 1;
        
        if (error)
            $display("ERROR @ 0x%h", test_addr);
        else
            $display("SUCCESS @ 0x%h", test_addr);
    endtask

    initial begin
        $display("--- Starting MMIO Decoder Testbench ---");

        // Test non-MMIO
        check_cs(16'h1000, 0,0,0,0, 0,0,0,0);
        // Test LEDs
        check_cs(16'hFF00, 1,0,0,0, 0,0,0,0);
        // Test Keys
        check_cs(16'hFF01, 0,1,0,0, 0,0,0,0);
        // Test Switches
        check_cs(16'hFF02, 0,0,1,0, 0,0,0,0);
        // Test Buzzer
        check_cs(16'hFF03, 0,0,0,1, 0,0,0,0);
        // Test UART
        check_cs(16'hFF10, 0,0,0,0, 1,0,0,0);
        check_cs(16'hFF1F, 0,0,0,0, 1,0,0,0);
        // Test 7-Seg
        check_cs(16'hFF20, 0,0,0,0, 0,1,0,0);
        check_cs(16'hFF2F, 0,0,0,0, 0,1,0,0);
        // Test PS/2
        check_cs(16'hFF30, 0,0,0,0, 0,0,1,0);
        check_cs(16'hFF3F, 0,0,0,0, 0,0,1,0);
        // Test Segment Registers
        check_cs(16'hFFF0, 0,0,0,0, 0,0,0,1);
        check_cs(16'hFFF1, 0,0,0,0, 0,0,0,1);
        
        // Boundary checks
        check_cs(16'hFEFF, 0,0,0,0, 0,0,0,0);
        check_cs(16'hFF0F, 0,0,0,0, 0,0,0,0);
        check_cs(16'hFFEF, 0,0,0,0, 0,0,0,0);

        $display("\n--- Testbench Finished ---");
        $finish;
    end
endmodule
