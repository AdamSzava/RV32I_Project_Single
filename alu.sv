module alu(
	input logic[3:0] alu_op, //8 bits is arbitrary right now
	input logic[31:0] a, b,
	output logic[31:0] result,
	output logic zero_flag
);
	
	assign zero_flag = (result == 32'b0);

	always_comb
		case(alu_op)
		
		4'b0000	:	result = a + b;	// add
		4'b0001	:	result = a - b;	// sub
		4'b0010	:	result = a << b[4:0]; //sll 
		4'b0011	:	result = {31'b0 , ($signed(a) < $signed(b))};	//slt
		4'b0100	:	result = {31'b0 , (a < b)};	//sltu
		4'b0101	:	result = a ^ b;	//xor
		4'b0110	:	result = a >> b[4:0]; //srl 
		4'b0111	:	result = $signed(a) >>> b[4:0]; //sra
		4'b1000	:	result = a | b;	//or
		4'b1001	:	result = a & b;	//and
		
		default	:	result = 32'b0;
		
		endcase
		

endmodule
