module adder(
	input logic[31:0] pc,b,
	output logic[31:0] pc_next
);

	assign pc_next = pc+b;
	
endmodule