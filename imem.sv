module imem #(
    parameter SIZE = 10,
    //parameter INIT_FILE = "riscvtest.txt"			
	 parameter INIT_FILE = "../../riscvtest.txt" // for questa
)(
    input logic [31:0] addr_in,
    output logic [31:0] inst
);

	// 2^WORDS 32bit memory words
    logic [31:0] mem [2**SIZE-1:0];

    initial
        if (INIT_FILE != "")
            $readmemh(INIT_FILE, mem);

		// memory is byte addressable, but instructions are word aligned
		// e.g. 0x0000_0000, 0x0000_0001, 0x0000_0002, and 0x0000_0003 all give the
		// same memory address when shifted right by 2, whereas 0x0000_0004 would not
    assign inst = mem[addr_in >> 2];

endmodule
