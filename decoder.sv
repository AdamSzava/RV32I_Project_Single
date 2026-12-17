module decoder(
	input logic[31:0] inst,
	output logic[6:0] op, funct7,
	output logic[4:0] rd, rs, rt,
	output logic[2:0] funct3
);

	always_comb begin
		op = inst[6:0];
		funct7 = inst[31:25];
		rd = inst[11:7];
		rs = inst[19:15];
		rt = inst[24:20];
		funct3 = inst[14:12];
	end

endmodule