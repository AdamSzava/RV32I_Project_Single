`timescale 1ns/1ps

module single_cycle_cpu_tb;

    logic clk = 0;
    logic reset;

    single_cycle_cpu dut(
        .clk(clk),
        .reset(reset)
    );

    always #5 clk = ~clk;

    initial begin
        reset = 1;
        #20;
        reset = 0;

        repeat (4000) @(posedge clk);
        #1;

        $display("Register 10 = %h", dut.reg_file1.mem[10]);

        $stop;
    end

endmodule