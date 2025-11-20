
module jtag_probe (
	probe,
	source,
	source_clk);	

	input	[16:0]	probe;
	output	[41:0]	source;
	input		source_clk;
endmodule
