`define AOW 4

module alu(
	input logic[`AOW-1:0] alu_op, //8 bits is arbitrary right now
	input logic[31:0] a, b,
	output logic[31:0] result,
	output logic zero_flag
);
	
	assign zero_flag = (result == 32'b0);

	always_comb
		case(alu_op)
		
		`AOW'b000	:	result = a + b;
		`AOW'b001	:	result = a - b;
		`AOW'b010	:	result = a << b[4:0]; //sll 
		`AOW'b011	:	result = {31'b0 , ($signed(a) < $signed(b))};
		`AOW'b100	:	result = {31'b0 , (a < b)};
		`AOW'b101	:	result = a ^ b;
		`AOW'b110	:	result = a >> b[4:0]; //srl 
		`AOW'b111	:	result = $signed(a) >>> b[4:0]; //sra
		`AOW'b1000	:	result = a | b;
		`AOW'b1001	:	result = a & b;
		
		default	:	result = 32'b0;
		
		endcase
		

endmodule