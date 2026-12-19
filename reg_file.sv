module reg_file(
	input logic clk, we,
	input logic[4:0] rd, rs, rt,
	input logic[31:0] data_in,
	output logic[31:0] a,b
);

	// 32 words of 32 bits
	logic[31:0] mem [31:0];
	
	// asynchronous read
	assign a = (rs == 5'd0) ? 32'b0 : mem[rs];
	assign b = (rt == 5'd0) ? 32'b0 : mem[rt];
	
	// synchronous write
	always_ff @(posedge clk) begin
		if (we) mem[rd] <= data_in;
	end

endmodule
