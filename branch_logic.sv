module branch_logic(
	input logic branching, branch_on_zero, zero_flag,
	output logic pc_next_mux
);
	//
	always_comb
		if (branching && (branch_on_zero == zero_flag)) pc_next_mux = 1;
		else pc_next_mux = 0;
	// alternatively:
	// assign pc_next_mux = branching && (branch_on_zero == zero_flag)
	
endmodule