// 4096 x 16-bit Read-Only Memory for .data section.

module data_rom (
    input  logic        clk,
    input  logic [11:0] addr,
    output logic [15:0] data_out
);

    localparam ROM_DEPTH = 4096;
    logic [15:0] rom_data [ROM_DEPTH-1:0];

    initial begin
        // Load the .data section memory image
        // The path should be relative to the simulation/synthesis directory
        $readmemh("../BasicPhoenixPort/bin/data.hex", rom_data);
    end

    // Synchronous Read
    always_ff @(posedge clk) begin
        data_out <= rom_data[addr];
    end

endmodule
