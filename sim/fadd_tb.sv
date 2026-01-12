module fadd_tb;
    reg         clk;
    reg         rst_n;
    reg         start;
    wire        done;
    reg  [15:0] a;
    reg  [15:0] b;
    wire [15:0] result;
    real smallest_normal;
    real largest_normal;
    real denormal_test;
    integer test_count = 0;
    integer pass_count = 0;
    integer fail_count = 0;
    import bf16_functions_pkg::*;

    // =========================================================================
    // TEST TASKS
    // =========================================================================

    task static test_add;
        input real a_real, b_real;
        input bit verbose;
        real expected_real, result_real;
        reg [15:0] a_bf, b_bf, exp_bf;
    begin
        test_count = test_count + 1;
        expected_real = a_real + b_real;

        a_bf = real_to_bf16(a_real);
        b_bf = real_to_bf16(b_real);
        exp_bf = real_to_bf16(expected_real);

        if (verbose) begin
            $display("Test %0d", test_count);
            $display("  A  =  %h  (%e)", a_bf, a_real);
            $display("  B  =  %h  (%e)", b_bf, b_real);
            $display("  Expected: %h (%e)", exp_bf, expected_real);
        end

        a = a_bf;
        b = b_bf;
        rst_n = 1;
        start = 1;
        #10;
        start = 0;
        #60;
        result_real = bf16_to_real(result);

        if (verbose) begin
            $display("  Result:   %h (%e)", result, result_real);
        end

        if (exp_bf == result) begin
            pass_count = pass_count + 1;
            if (verbose) begin
                $display("  [PASS]\n");
            end
        end else begin
            if (verbose) begin
                $display("  [FAILED]");
                $display("    Difference: %e\n", result_real - expected_real);
            end
            fail_count = fail_count + 1;
        end

        // Wait between tests
        repeat(3) @(posedge clk);
    end
    endtask

    task static basic_tests;
        input bit verbose;
        begin
        test_count = 0;
        pass_count = 0;
        fail_count = 0;
        test_add(1.212, 3.11, verbose);
        test_add(-2.0, 3.11, verbose);
        test_add(3.0, -3.11, verbose);
        test_add(0.0, 0.0, verbose);
        test_add(1.5, 0.0, verbose);
        test_add(0.0, 2.75, verbose);
        test_add(0.0, -0.0, verbose);
        test_add(-0.0, 0.0, verbose);
        test_add(-0.0, -0.0, verbose);

        $display("========== BASIC TESTS SUMMARY ==========");
        $display("Test count: %0d", test_count);
        $display("Pass count: %0d", pass_count);
        $display("Fail count: %0d", fail_count);
        $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static edge_case_tests;
        input bit verbose;
        begin
        test_count = 0;
        pass_count = 0;
        fail_count = 0;
        // Denormal numbers (subnormals)
        test_add(1.0e-40, 2.0e-40, verbose);
        test_add(1.17549435e-38, 1.0e-40, verbose);

        // Overflow cases
        test_add(3.4e38, 3.4e38, verbose);
        test_add(-3.4e38, -3.4e38, verbose);
        test_add(1.0e38, 1.0e38, verbose);

        // Underflow cases
        test_add(1.0e-40, -1.0e-40, verbose);
        test_add(1.0e-38, -1.0e-38, verbose);

        // Special IEEE values
        test_add(0.0, -0.0, verbose);
        test_add($bitstoreal(16'h7F80), 1.0, verbose);
        test_add($bitstoreal(16'hFF80), 1.0, verbose);
        test_add($bitstoreal(16'h7F80), $bitstoreal(16'h7F80), verbose);
        test_add($bitstoreal(16'hFF80), $bitstoreal(16'hFF80), verbose);
        test_add($bitstoreal(16'h7F80), $bitstoreal(16'hFF80), verbose);

        // NaN tests
        test_add($bitstoreal(16'h7FC0), 1.0, verbose);
        test_add(1.0, $bitstoreal(16'h7FC0), verbose);
        test_add($bitstoreal(16'h7FC0), $bitstoreal(16'h7FC0), verbose);

        // Boundary values
        test_add($bitstoreal(16'h7F7F), 1.0, verbose);
        test_add($bitstoreal(16'h0080), $bitstoreal(16'h0080), verbose);
        test_add($bitstoreal(16'h0001), $bitstoreal(16'h0001), verbose);

        $display("\n========== EDGE CASE TESTS SUMMARY ==========");
        $display("Test count: %0d", test_count);
        $display("Pass count: %0d", pass_count);
        $display("Fail count: %0d", fail_count);
        $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static cancellation_tests;
        input bit verbose;  // Add verbose parameter
        begin
        test_count = 0;
        pass_count = 0;
        fail_count = 0;

        // Near-cancellation (loss of precision)
        test_add(1.0000001e10, -1.0e10, verbose);
        test_add(1.000001e5, -1.0e5, verbose);
        test_add(1.0001, -1.0, verbose);

        // Exact cancellation to zero
        test_add(1.5, -1.5, verbose);
        test_add(3.14159, -3.14159, verbose);

        // Cancellation with denormals
        test_add(1.0e-40, -1.0e-40, verbose);
        test_add(1.0e-38, -0.9999e-38, verbose);

        $display("\n========== CANCELLATION TESTS SUMMARY ==========");
        $display("Test count: %0d", test_count);
        $display("Pass count: %0d", pass_count);
        $display("Fail count: %0d", fail_count);
        $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static rounding_tests;
        input bit verbose;  // Add verbose parameter
        begin
        test_count = 0;
        pass_count = 0;
        fail_count = 0;
        if (verbose) begin
            $display("\n========== ROUNDING TESTS ==========");
        end

        // Tests that require rounding
        test_add(1.0, 1.0e-3, verbose);
        test_add(1.0, 1.0e-4, verbose);
        test_add(1.0, 1.0e-5, verbose);

        // Rounding near boundaries
        test_add(1.999999, 0.000001, verbose);
        test_add(2.000001, -0.000001, verbose);

        // Tie cases (round to nearest even)
        test_add(1.5, 0.5, verbose);
        test_add(2.5, 0.5, verbose);

        $display("\n========== ROUNDING TESTS SUMMARY ==========");
        $display("Test count: %0d", test_count);
        $display("Pass count: %0d", pass_count);
        $display("Fail count: %0d", fail_count);
        $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static random_tests;
        input integer num_tests;
        input bit verbose;  // Add verbose parameter
        integer i;
        reg [15:0] a_bf, b_bf;
        real a_real, b_real;
        integer seed = 123456789;
        begin
        test_count = 0;
        pass_count = 0;
        fail_count = 0;

        for (i = 0; i < num_tests; i++) begin
            a_bf = $random(seed);
            b_bf = $random(seed);

            a_real = bf16_to_real(a_bf);
            b_real = bf16_to_real(b_bf);

            test_add(a_real, b_real, verbose);
        end

        $display("\n========== RANDOM TESTS SUMMARY ==========");
        $display("Test count: %0d", test_count);
        $display("Pass count: %0d", pass_count);
        $display("Fail count: %0d", fail_count);
        $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static special_value_tests;
        input bit verbose;  // Add verbose parameter
        real special_values[6];
        integer i, j;
        begin
        test_count = 0;
        pass_count = 0;
        fail_count = 0;

        special_values[0] = 0.0;
        special_values[1] = -0.0;
        special_values[2] = $bitstoreal(16'h7F80);
        special_values[3] = $bitstoreal(16'hFF80);
        special_values[4] = $bitstoreal(16'h7FC0);
        special_values[5] = $bitstoreal(16'h7F7F);

        for (i = 0; i < 6; i++) begin
            for (j = 0; j < 6; j++) begin
                test_add(special_values[i], special_values[j], verbose);
            end
        end

        $display("\n========== SPECIAL VALUE TESTS SUMMARY ==========");
        $display("Test count: %0d", test_count);
        $display("Pass count: %0d", pass_count);
        $display("Fail count: %0d", fail_count);
        $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static magnitude_tests;
        input bit verbose;
        begin
            test_count = 0;
            pass_count = 0;
            fail_count = 0;
            
            // Very large + very small
            test_add(3.0e38, 1.0e-38, verbose);
            test_add(-3.0e38, 1.0e-38, verbose);
            
            // Large + moderate
            test_add(1.0e20, 1.0e10, verbose);
            test_add(1.0e20, -1.0e10, verbose);
            
            // Moderate + very small
            test_add(1.0e10, 1.0e-20, verbose);
            test_add(1.0e10, -1.0e-20, verbose);
            
            // Numbers with many orders of magnitude difference
            test_add(1.0e10, 1.0e-10, verbose);
            test_add(1.0e10, -1.0e-10, verbose);
            
            // Gradual underflow series
            test_add(1.0e-38, 1.0e-39, verbose);
            test_add(1.0e-39, 1.0e-40, verbose);
            test_add(1.0e-40, 1.0e-41, verbose);
            
            $display("\n========== MAGNITUDE TESTS SUMMARY ==========");
            $display("Test count: %0d", test_count);
            $display("Pass count: %0d", pass_count);
            $display("Fail count: %0d", fail_count);
            $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static power_of_two_tests;
        input bit verbose;
        begin
            test_count = 0;
            pass_count = 0;
            fail_count = 0;
            
            // Exact powers of two
            test_add(1.0, 1.0, verbose);
            test_add(2.0, 2.0, verbose);
            test_add(4.0, 4.0, verbose);
            test_add(8.0, 8.0, verbose);
            test_add(16.0, 16.0, verbose);
            test_add(32.0, 32.0, verbose);
            test_add(64.0, 64.0, verbose);
            test_add(128.0, 128.0, verbose);
            test_add(256.0, 256.0, verbose);
            
            // Mixed powers of two
            test_add(1.0, 2.0, verbose);
            test_add(2.0, 4.0, verbose);
            test_add(4.0, 8.0, verbose);
            test_add(8.0, 16.0, verbose);
            test_add(16.0, 32.0, verbose);
            
            // Negative powers of two
            test_add(-1.0, -2.0, verbose);
            test_add(-2.0, -4.0, verbose);
            test_add(-4.0, -8.0, verbose);
            
            // Mixed signs
            test_add(1.0, -2.0, verbose);
            test_add(2.0, -4.0, verbose);
            test_add(-4.0, 8.0, verbose);
            
            // Fractional powers of two (2^-n)
            test_add(0.5, 0.5, verbose);
            test_add(0.25, 0.25, verbose);
            test_add(0.125, 0.125, verbose);
            test_add(0.0625, 0.0625, verbose);
            
            $display("\n========== POWER-OF-TWO TESTS SUMMARY ==========");
            $display("Test count: %0d", test_count);
            $display("Pass count: %0d", pass_count);
            $display("Fail count: %0d", fail_count);
            $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static complement_tests;
        input bit verbose;
        begin
            test_count = 0;
            pass_count = 0;
            fail_count = 0;
            
            // Sum to 1.0
            test_add(0.25, 0.75, verbose);
            test_add(0.333333, 0.666667, verbose);
            test_add(0.5, 0.5, verbose);
            test_add(0.1, 0.9, verbose);
            
            // Sum to 0.0 (already in cancellation, but more cases)
            test_add(0.001, -0.001, verbose);
            test_add(1.0e-10, -1.0e-10, verbose);
            test_add(3.14159e10, -3.14159e10, verbose);
            
            // Sum to power of two
            test_add(1.5, 0.5, verbose);      // Sum to 2.0
            test_add(3.75, 0.25, verbose);    // Sum to 4.0
            test_add(7.875, 0.125, verbose);  // Sum to 8.0
            
            // Sum to pi
            test_add(3.0, 0.1415926535, verbose);
            test_add(1.0, 2.1415926535, verbose);
            
            // Sum to e
            test_add(2.0, 0.7182818284, verbose);
            test_add(1.0, 1.7182818284, verbose);
            
            $display("\n========== COMPLEMENT TESTS SUMMARY ==========");
            $display("Test count: %0d", test_count);
            $display("Pass count: %0d", pass_count);
            $display("Fail count: %0d", fail_count);
            $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static corner_combination_tests;
        input bit verbose;
        begin
            test_count = 0;
            pass_count = 0;
            fail_count = 0;
            
            // Denormal + Normal boundary cases
            test_add($bitstoreal(16'h0080), $bitstoreal(16'h007F), verbose);  // Min normal + Max denormal
            test_add($bitstoreal(16'h0080), $bitstoreal(16'h0080), verbose);  // Min normal + Min normal
            test_add($bitstoreal(16'h007F), $bitstoreal(16'h007F), verbose);  // Max denormal + Max denormal
            
            // Exponent transition cases
            test_add($bitstoreal(16'h3F80), $bitstoreal(16'h3F80), verbose);  // 1.0 + 1.0
            test_add($bitstoreal(16'h3F80), $bitstoreal(16'h3F00), verbose);  // 1.0 + 0.5
            test_add($bitstoreal(16'h3F80), $bitstoreal(16'h4000), verbose);  // 1.0 + 2.0
            
            // Sign change with similar magnitude
            test_add(1.00001, -1.0, verbose);
            test_add(1.0, -1.00001, verbose);
            test_add(1.0000001, -1.0, verbose);
            test_add(1.0, -1.0000001, verbose);
            
            // Gradual overflow
            test_add($bitstoreal(16'h7F7E), $bitstoreal(16'h7F7E), verbose);  // Just below max
            test_add($bitstoreal(16'h7F7E), $bitstoreal(16'h0001), verbose);  // Add small amount
            
            // Multiple rounding scenarios
            test_add(1.0, 0.0009765625, verbose);    // 1 + 2^-10
            test_add(1.0, 0.00048828125, verbose);   // 1 + 2^-11
            test_add(1.0, 0.000244140625, verbose);  // 1 + 2^-12
            
            $display("\n========== CORNER COMBINATION TESTS SUMMARY ==========");
            $display("Test count: %0d", test_count);
            $display("Pass count: %0d", pass_count);
            $display("Fail count: %0d", fail_count);
            $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    initial begin
        $dumpfile("scripts/wave.vcd");
        $dumpvars(0, fadd_tb);

        $display("%e", bf16_to_real(16'h4190)); //18
        $display("%e", bf16_to_real(16'h4160)); //14
        $display("%e", bf16_to_real(16'h4120)); //10
        $display("%e", bf16_to_real(16'h4100)); //8
        $display("%e", bf16_to_real(16'h4080)); //4
        $display("%e", bf16_to_real(16'h4000)); //2

        $display("%h", real_to_bf16(2)); //4000
        $display("%h", real_to_bf16(4)); //4080
        $display("%h", real_to_bf16(8)); //4100
        $display("%h", real_to_bf16(16)); //4180
        $display("%h", real_to_bf16(32)); //4200
        $display("%h", real_to_bf16(64)); //4280

        basic_tests(0);
        edge_case_tests(0);
        cancellation_tests(0);
        rounding_tests(0);
        special_value_tests(0);
        magnitude_tests(0);
        power_of_two_tests(0);
        complement_tests(0);
        corner_combination_tests(0);
        random_tests(3000, 0);
        $finish;
    end

    // =========================================================================
    // DUT INSTANTIATION
    // =========================================================================

    fadd dut (
        .clk(clk),
        .rst_n(rst_n),
        .start_i(start),
        .bf_num_a_i(a),
        .bf_num_b_i(b),
        .result_o(result),
        .done_o(done)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

endmodule
