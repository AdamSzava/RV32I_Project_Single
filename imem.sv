module imem #(
    parameter WORDS = 10,
    parameter INIT_FILE = "riscvtest.txt"
)(
    input logic [31:0] addr_in,
    output logic [31:0] inst
);

	logic[31:0] mem [2**(WORDS)-1: 0];
	
	initial
    $readmemh(INIT_FILE, mem);
	
	assign inst = mem[addr_in >> 2]; // since we ignore the bottom two bits
	// its not possible for this module to get unaligned from words

endmodule