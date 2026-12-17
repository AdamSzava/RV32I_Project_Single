module dmem #(parameter WORDS = 6) (
	input logic clk, we,
	input logic[31:0] addr, data_in,
	output logic[31:0] data_out,
	output logic[31:0] test
);

	logic[31:0] mem [2**WORDS-1:0];
	
	assign data_out = mem[addr >> 2];
	assign test = mem[100];
	
	always_ff @(posedge clk)
		if (we) mem[addr >> 2] <= data_in;
		
	// this is also completely word aligned, but this will have to be
		// changed for sh and sb

endmodule