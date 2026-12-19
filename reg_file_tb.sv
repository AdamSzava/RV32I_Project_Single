`timescale 1ns/1ps

module reg_file_tb;

    // Internal testbench signals
    logic clk, we;
    logic [4:0] rd, rs, rt;
    logic [31:0] data_in, a, b;

    // Counters
    int tests, errors;

    // Instantiate the DUT
    reg_file dut (
        .clk(clk),
        .we(we),
        .rd(rd),
        .rs(rs),
        .rt(rt),
        .data_in(data_in),
        .a(a),
        .b(b)
    );

    // Generate a 10 ns clock period
    always #5 clk = ~clk;

    // Generate a distinct test value for each nonzero register
    function automatic logic [31:0] test_value(
        input logic [4:0] address
    );
        if (address == 5'd0)
            return 32'b0;
        else
				// insert arbitrary pattern, distinct for each register
            return 32'hA5A50000 | {27'b0, address}; 
    endfunction

    // Apply a write request for exactly one rising clock edge.
    task automatic write_reg(
        input logic enable,
        input logic [4:0] address,
        input logic [31:0] value
    );
        @(negedge clk);
        we = enable;
        rd = address;
        data_in = value;

        @(posedge clk);
        #1;
        we = 1'b0;
    endtask

    // Check both asynchronous read ports
    task automatic check_read(
        input logic [4:0] address_a, address_b,
        input logic [31:0] expected_a, expected_b
    );
        rs = address_a;
        rt = address_b;

        #1; // Let combinational outputs settle
        tests++;

        if ((a !== expected_a) || (b !== expected_b)) begin
            errors++;
            $display("FAIL rs=%0d rt=%0d a=%08h expected_a=%08h b=%08h expected_b=%08h",
                     rs, rt, a, expected_a, b, expected_b);
        end else begin
            $display("PASS rs=%0d rt=%0d a=%08h b=%08h",
                     rs, rt, a, b);
        end
    endtask

    initial begin
        clk = 1'b0;
        we = 1'b0;
        rd = 5'b0;
        rs = 5'b0;
        rt = 5'b0;
        data_in = 32'b0;
        tests = 0;
        errors = 0;

        // 1. x0 reads as zero even before any clocked write
        check_read(5'd0, 5'd0, 32'b0, 32'b0);

        // 2. Write distinct values into all 31 writable registers
        for (int i = 1; i < 32; i++)
            write_reg(1'b1, i[4:0], test_value(i[4:0]));

        // 3. Read all 32 registers through both read ports.
        // Check before the next rising edge to verify asynchronous reads.
        for (int i = 0; i < 32; i++) begin
            @(negedge clk);
            check_read(
                i[4:0],
                5'd31 - i[4:0],
                test_value(i[4:0]),
                test_value(5'd31 - i[4:0])
            );
        end

        // 4. Attempt to write to x0
        write_reg(1'b1, 5'd0, 32'hFFFFFFFF);
        check_read(5'd0, 5'd0, 32'b0, 32'b0);

        // 5. Verify that a disabled write does not modify x5
        write_reg(1'b0, 5'd5, 32'hDEADBEEF);
        check_read(5'd5, 5'd6,
                   test_value(5'd5), test_value(5'd6));

        // 6. Write must not take effect before the rising edge
        @(negedge clk);
        we = 1'b1;
        rd = 5'd10;
        data_in = 32'h12345678;

        check_read(5'd10, 5'd11,
                   test_value(5'd10), test_value(5'd11));

        // 7. After the rising edge, x10 must contain its new value
        @(posedge clk);
        #1;
        we = 1'b0;

        check_read(5'd10, 5'd11,
                   32'h12345678, test_value(5'd11));

        // 8. Both ports read the same register simultaneously
        check_read(5'd10, 5'd10,
                   32'h12345678, 32'h12345678);

        $display("REGISTER FILE TEST SUMMARY: %0d tests, %0d errors",
                 tests, errors);

        if (errors != 0)
            $fatal(1, "Register file verification failed");
        else
            $stop;
    end

endmodule