module branch_logic(
	input logic branching, branch_on_zero, zero_flag,
	output logic pc_next_mux
);
	// simple separated control module which determines if the branch will occur
	// based on branching and branch_on_zero from the control unit and zero_flag from
	// the alu.
	assign pc_next_mux = branching && (branch_on_zero == zero_flag);
endmodule
