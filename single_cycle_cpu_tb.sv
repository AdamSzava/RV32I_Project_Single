`timescale 1ns/1ps

module single_cycle_cpu_tb;

    logic clk, reset;
    int tests, errors;

    // Instantiate the entire processor
    single_cycle_cpu dut (
        .clk(clk),
        .reset(reset)
    );

    // Generate a 10 ns clock period
    always #5 clk = ~clk;

    // Reusable task for checking a 32-bit value
    task automatic check_value(
        input string test_name,
        input logic [31:0] actual, expected
    );
        tests++;

        if (actual !== expected) begin
            errors++;
            $display("FAIL: %s actual=%08h expected=%08h",
                     test_name, actual, expected);
        end else begin
            $display("PASS: %s = %08h", test_name, actual);
        end
    endtask

    initial begin
        clk = 1'b0;
        reset = 1'b1;
        tests = 0;
        errors = 0;

        // Reset the program counter
        repeat (2) @(posedge clk);
        @(negedge clk);
        reset = 1'b0;

        // Execute the program loaded by imem
        repeat (4000) @(posedge clk);
        #1;

        // Check results in the register file
        check_value("Prime count (x10)",
                    dut.reg_file1.mem[10], 32'd54);

        check_value("Prime sum (x11)", dut.reg_file1.mem[11], 32'd6081);

        check_value("Largest prime (x12)", dut.reg_file1.mem[12], 32'd251);

        // Check results stored in data memory
        check_value("Prime count (0x200)",
                    dut.dmem1.mem[128], 32'd54);

        check_value("Prime sum (0x204)",
                    dut.dmem1.mem[129], 32'd6081);

        check_value("Largest prime (0x208)",
                    dut.dmem1.mem[130], 32'd251);

        // Check that the processor reached the end of the terminal loop
        check_value("Final PC", dut.pc_current, 32'h0000008C);

        $display("CPU TEST SUMMARY: %0d tests, %0d errors", tests, errors);

        if (errors != 0)
            $fatal(1, "CPU verification failed");
        else
            $stop;
    end

endmodule