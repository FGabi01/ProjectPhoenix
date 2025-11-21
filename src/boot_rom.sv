// 256 x 16-bit Read-Only Memory for boot instructions.
// This basic bootloader contains only NOP instructions (16'h0000).

module boot_rom (
    input  logic [7:0] addr,
    output logic [15:0] data_out
);

    localparam ROM_DEPTH = 256;
	 logic [15:0] rom_data [ROM_DEPTH-1:0];
	 
	 initial begin
	     for (int i=0; i < ROM_DEPTH; i++) begin
		      rom_data[i] = 16'h0000;
		  end
		  // The path to the hex file should be relative to the Quartus project
		  // root directory. For example: "src/bootloader.hex".
		  $readmemh("../ProjectPhoenix/src/bootloader.hex", rom_data);
	 end
	 assign data_out = rom_data[addr];
endmodule
