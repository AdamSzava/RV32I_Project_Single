module imem #(parameter WORDS = 10) (
	input logic[31:0] addr_in,
	output logic[31:0] inst
);

	logic[31:0] mem [2**(WORDS)-1: 0];
	
	initial
		$readmemh(
        "C:/Users/Adam/Quartus/RV32I_Project/riscvtest.txt",
        mem
    );
	
	assign inst = mem[addr_in >> 2]; // since we ignore the bottom two bits
	// its not possible for this module to get unaligned from words

endmodule