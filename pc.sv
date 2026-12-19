module pc(
	input logic clk, reset, en,
	input logic[31:0] pc_next,
	output logic[31:0] pc_out
);

	always_ff @(posedge clk)
		if (reset) // resets back to starting address 0
			pc_out <= 32'b0;
		else if (en) // if enabled
			pc_out <= pc_next;

endmodule
