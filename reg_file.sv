module reg_file(
	input logic clk, we,
	input logic[4:0] rd, rs, rt,
	input logic[31:0] data_in,
	output logic[31:0] a,b,
	output logic[31:0] test
);

	logic[31:0] mem [31:0];
	
	assign a = mem[rs];
	assign b = mem[rt];
	assign test = mem[10];
	
	always_ff @(posedge clk) begin
		if (we) mem[rd] <= data_in;
		mem[0] = 0;
		mem[1] = 1;
	end

endmodule