`timescale 1ns/1ps

module single_cycle_cpu_tb;

    logic clk, reset;

    single_cycle_cpu dut (
        .clk(clk),
        .reset(reset)
    );

    // Generate a 100 MHz clock
    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        reset = 1;

        repeat (2) @(posedge clk);
        @(negedge clk);
        reset = 0;

        // Execute 4000 clock cycles
        repeat (4000) @(posedge clk);

        #1;
        $stop;
    end

endmodule