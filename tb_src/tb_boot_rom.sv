`timescale 1ns / 1ps

module tb_boot_rom;

    logic [7:0]  addr;
    logic [15:0] data_out;

    // Instantiate the boot_rom
    boot_rom uut (
        .addr(addr),
        .data_out(data_out)
    );

    initial begin
        $display("Starting boot_rom testbench...");
        addr = 8'h00;
        #10;
        if (data_out !== 16'h0000) begin
            $display("ERROR: Address 0x%02h expected 0x0000, got 0x%04h", addr, data_out);
            $stop;
        end

        addr = 8'hFF;
        #10;
        if (data_out !== 16'h0000) begin
            $display("ERROR: Address 0x%02h expected 0x0000, got 0x%04h", addr, data_out);
            $stop;
        end
        
        addr = 8'hA5;
        #10;
        if (data_out !== 16'h0000) begin
            $display("ERROR: Address 0x%02h expected 0x0000, got 0x%04h", addr, data_out);
            $stop;
        end

        $display("Test passed!");
        $finish;
    end

endmodule
