module imem #(
    parameter WORDS = 10,
    parameter INIT_FILE = "riscvtest.txt"
)(
    input logic [31:0] addr_in,
    output logic [31:0] inst
);

    logic [31:0] mem [2**WORDS-1:0];

    initial
        if (INIT_FILE != "")
            $readmemh(INIT_FILE, mem);

    assign inst = mem[addr_in >> 2];

endmodule