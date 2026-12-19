module dmem #(parameter WORDS = 10) (
    input logic clk,
    input logic [3:0] wen,
    input logic [31:0] addr, data_in,
    output logic [31:0] data_out
);

	// 2^WORDS 32bit memory words
    logic [31:0] mem [2**WORDS-1:0];

	// word aligned read (lb and lh are handled externally by the ISU)
    assign data_out = mem[addr >> 2];

	// to distinguish between sw, sh, sb, the LSU sends the control signal wen
    always_ff @(posedge clk) begin
        if (wen[0])
            mem[addr >> 2][7:0] <= data_in[7:0];

        if (wen[1])
            mem[addr >> 2][15:8] <= data_in[15:8];

        if (wen[2])
            mem[addr >> 2][23:16] <= data_in[23:16];

        if (wen[3])
            mem[addr >> 2][31:24] <= data_in[31:24];
    end

endmodule
