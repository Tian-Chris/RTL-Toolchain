`timescale 1ns/1ps

module add_tb;

    // Parameters
    localparam WIDTH = 8;

    // Signals
    logic clk;
    logic rst_n;
    logic start;
    logic [WIDTH-1:0] a, b;
    logic [WIDTH-1:0] sum;
    logic done;

    // Clock generation
    initial clk = 0;
    always #5 clk = ~clk; // 100 MHz

    // Instantiate the multi-cycle adder
    add #(.WIDTH(WIDTH)) dut (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .a(a),
        .b(b),
        .sum(sum),
        .done(done)
    );

    // Test stimulus
    initial begin
        // Waveform dump
        $dumpfile("scripts/adder_wave.vcd");
        $dumpvars(0, tb_multi_cycle_adder);

        // Reset
        rst_n = 0;
        start = 0;
        a = 0;
        b = 0;
        #20;
        rst_n = 1;

        // Test 1: small numbers
        a = 8'd7;
        b = 8'd3;
        start = 1;
        @(posedge clk);
        start = 0;
        wait(done);
        $display("Test 1: %0d + %0d = %0d (expected 10)", a, b, sum);

        // Test 2: maximum numbers
        a = 8'd255;
        b = 8'd1;
        start = 1;
        @(posedge clk);
        start = 0;
        wait(done);
        $display("Test 2: %0d + %0d = %0d (expected 0 with wraparound if 8-bit)", a, b, sum);

        // Test 3: random tests
        repeat (5) begin
            a = $urandom_range(0, 255);
            b = $urandom_range(0, 255);
            start = 1;
            @(posedge clk);
            start = 0;
            wait(done);
            $display("Random test: %0d + %0d = %0d (expected %0d)", a, b, sum, a+b);
        end

        $display("All tests finished");
        $finish;
    end

    // Optional monitor
    initial begin
        $monitor("time=%0t clk=%b start=%b a=%0d b=%0d sum=%0d done=%b",
                 $time, clk, start, a, b, sum, done);
    end

endmodule
