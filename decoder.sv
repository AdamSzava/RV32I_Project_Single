module decoder(
	input logic[31:0] inst,
	output logic[6:0] op, funct7,
	output logic[4:0] rd, rs, rt,
	output logic[2:0] funct3,
	output logic[31:0] imm
);

	always_comb begin
	
		//set defaults
		op = inst[6:0];
		funct7 = 7'b0;
		rd = 5'b0;
		rs = 5'b0;
		rt = 5'b0;
		funct3 = 7'b0;
		imm = 32'b0;
		
		
		case(op)
			// R type
			7'd51	:	begin
				op = inst[6:0];
				funct7 = inst[31:25];
				rd = inst[11:7];
				rs = inst[19:15];
				rt = inst[24:20];
				funct3 = inst[14:12];
			end
			// I type
			7'd3, 7'd19, 7'd103	:	begin
				op = inst[6:0];
				funct7 = inst[31:25];
				rd = inst[11:7];
				rs = inst[19:15];
				funct3 = inst[14:12];
				imm = {{20{inst[31]}}, inst[31:20]};
			end
			// S type
			7'd35	:	begin
				op = inst[6:0];
				rs = inst[19:15];
				rt = inst[24:20];
				funct3 = inst[14:12];
				imm = {{20{inst[31]}}, inst[31:25], inst[11:7]};
			end
			// B type
			7'd99	:	begin
				op = inst[6:0];
				funct3 = inst[14:12];
				rs = inst[19:15];
				rt = inst[24:20];
				imm = {{20{inst[31]}}, inst[7], inst[30:25], inst[11:8], 1'b0};
			end
			
			// U type 55
			7'd55, 7'd23	:	begin
				op = inst[6:0];
				rd = inst[11:7];
				imm = {inst[31:12], 12'b0};
				
			end
			
			// J type
			7'd111	:	begin
				op = inst[6:0];
				rd = inst[11:7];
				imm = {{11{inst[31]}}, inst[31], inst[19:12], inst[20],inst[30:21], 1'b0};
			end
			
			default:	;
		
		endcase
	end

endmodule