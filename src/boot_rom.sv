// 256 x 16-bit Read-Only Memory for boot instructions.
// This basic bootloader contains only NOP instructions (16'h0000).

module boot_rom (
    input  logic        clk,      // <--- Add Clock
    input  logic [7:0]  addr,
    output logic [15:0] data_out
);

    localparam ROM_DEPTH = 4096;
    logic [15:0] rom_data [ROM_DEPTH-1:0];

    initial begin
        /*for (int i=0; i < ROM_DEPTH; i++) begin
             rom_data[i] = 16'h0000;
        end*/
        $readmemh("../ProjectPhoenix/src/bootloader.hex", rom_data);
    end

    // Synchronous Read
    always_ff @(posedge clk) begin
        data_out <= rom_data[addr];
    end

endmodule