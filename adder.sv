module adder(
	input logic[31:0] pc,
	output logic[31:0] pc_next
);

	assign pc_next = pc+4;
	
endmodule