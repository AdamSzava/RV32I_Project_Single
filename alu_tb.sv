`timescale 1ns/1ps

module alu_tb; // note that the tb has no i/o
	// internal signals we need
    logic [3:0]  alu_op;
    logic [31:0] a, b, result;
    logic        zero_flag;

	// counters
    int tests, errors;

	// helpful mnemonics
    localparam logic [3:0]
        ADD  = 4'd0, SUB  = 4'd1, SLL  = 4'd2,
        SLT  = 4'd3, SLTU = 4'd4, XOR_ = 4'd5,
        SRL  = 4'd6, SRA  = 4'd7, OR_  = 4'd8,
        AND_ = 4'd9;

	// instantiate the dut, connect it to the signals we wanted
    alu dut (
        .alu_op(alu_op),
        .a(a),
        .b(b),
        .result(result),
        .zero_flag(zero_flag)
    );

	 // define a resuable test of applying the signals to the input and
		// comparing it to the expected result
    task automatic check_alu(
        input logic [3:0]  operation,
        input logic [31:0] operand_a, operand_b,
        input logic [31:0] expected		// tasks have their own i/o
    );
		// connect the inputs of the task to the signals in the tb
        logic expected_zero;
        alu_op = operation;
        a = operand_a;
        b = operand_b;

        #10; // Let combinational outputs settle.
        expected_zero = (expected == 32'b0);
        tests++;

        if ((result !== expected) ||
            (zero_flag !== expected_zero)) begin
            errors++;
            $error("FAIL op=%0d a=%08h b=%08h result=%08h expected=%08h zero=%b expected_zero=%b",
                   operation, a, b, result, expected, zero_flag, expected_zero);
        end else begin
            $display("PASS op=%0d a=%08h b=%08h result=%08h zero=%b",
                     operation, a, b, result, zero_flag);
        end
    endtask

    initial begin
        tests = 0;
        errors = 0;

        // Addition and subtraction: wraparound and zero.
        check_alu(ADD,  32'h00000001, 32'h00000002, 32'h00000003);
        check_alu(ADD,  32'hFFFFFFFF, 32'h00000001, 32'h00000000);
        check_alu(ADD,  32'h7FFFFFFF, 32'h00000001, 32'h80000000);
        check_alu(SUB,  32'h00000005, 32'h00000003, 32'h00000002);
        check_alu(SUB,  32'h00000000, 32'h00000001, 32'hFFFFFFFF);
        check_alu(SUB,  32'h12345678, 32'h12345678, 32'h00000000);
        check_alu(SUB,  32'h80000000, 32'h00000001, 32'h7FFFFFFF);

        // Left shifts: shift amounts 0, 31, 32, and 63.
        check_alu(SLL,  32'h00000001, 32'h00000003, 32'h00000008);
        check_alu(SLL,  32'h12345678, 32'h00000000, 32'h12345678);
        check_alu(SLL,  32'h00000001, 32'h0000001F, 32'h80000000);
        check_alu(SLL,  32'h12345678, 32'h00000020, 32'h12345678);
        check_alu(SLL,  32'h00000001, 32'h0000003F, 32'h80000000);

        // Signed and unsigned comparisons, including signed extremes.
        check_alu(SLT,  32'hFFFFFFFF, 32'h00000001, 32'h00000001);
        check_alu(SLT,  32'h00000001, 32'hFFFFFFFF, 32'h00000000);
        check_alu(SLT,  32'h80000000, 32'h7FFFFFFF, 32'h00000001);
        check_alu(SLT,  32'h00000005, 32'h00000005, 32'h00000000);
        check_alu(SLTU, 32'hFFFFFFFF, 32'h00000001, 32'h00000000);
        check_alu(SLTU, 32'h00000001, 32'hFFFFFFFF, 32'h00000001);
        check_alu(SLTU, 32'h80000000, 32'h7FFFFFFF, 32'h00000000);
        check_alu(SLTU, 32'h00000005, 32'h00000005, 32'h00000000);

        // XOR.
        check_alu(XOR_, 32'hAAAAAAAA, 32'h55555555, 32'hFFFFFFFF);
        check_alu(XOR_, 32'h12345678, 32'h12345678, 32'h00000000);

        // Logical and arithmetic right shifts.
        check_alu(SRL,  32'h80000000, 32'h00000001, 32'h40000000);
        check_alu(SRL,  32'hFFFFFFFF, 32'h0000001F, 32'h00000001);
        check_alu(SRL,  32'h80000000, 32'h00000020, 32'h80000000);
        check_alu(SRL,  32'h80000000, 32'h0000003F, 32'h00000001);
        check_alu(SRA,  32'h80000000, 32'h00000001, 32'hC0000000);
        check_alu(SRA,  32'h80000000, 32'h0000001F, 32'hFFFFFFFF);
        check_alu(SRA,  32'h80000000, 32'h00000020, 32'h80000000);
        check_alu(SRA,  32'h80000000, 32'h0000003F, 32'hFFFFFFFF);
        check_alu(SRA,  32'h7FFFFFFF, 32'h00000001, 32'h3FFFFFFF);

        // OR and AND.
        check_alu(OR_,  32'hAAAAAAAA, 32'h55555555, 32'hFFFFFFFF);
        check_alu(OR_,  32'h00000000, 32'h00000000, 32'h00000000);
        check_alu(AND_, 32'hAAAAAAAA, 32'h55555555, 32'h00000000);
        check_alu(AND_, 32'h12345678, 32'hFFFFFFFF, 32'h12345678);

        // Your ALU's specified default behaviour for unused encodings.
        for (int op = 10; op < 16; op++)
            check_alu(op[3:0], 32'hFFFFFFFF, 32'h12345678, 32'h00000000);

        $display("ALU TEST SUMMARY: %0d tests, %0d errors", tests, errors);
        if (errors != 0)
            $fatal(1, "ALU verification failed");
        else
            $stop;
    end
endmodule
