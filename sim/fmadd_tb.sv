    module fmadd_tb;
    reg         clk;
    reg         rst_n;
    reg         start;
    wire        done;
    reg  [15:0] a;
    reg  [15:0] b;
    reg  [15:0] c;          // Additional input for FMA
    wire [15:0] result;
    integer test_count = 0;
    integer pass_count = 0;
    integer fail_count = 0;
    import bf16_functions_pkg::*;

    // =========================================================================
    // TEST TASKS
    // =========================================================================

    task static test_add;
        input real a_real, b_real, c_real;
        input bit verbose;
        real expected_real, result_real;
        reg [15:0] a_bf, b_bf, c_bf, exp_bf;
    begin
        test_count = test_count + 1;
        // FMA operation: a * b + c
        expected_real = (a_real * b_real) + c_real;

        a_bf = real_to_bf16(a_real);
        b_bf = real_to_bf16(b_real);
        c_bf = real_to_bf16(c_real);
        exp_bf = real_to_bf16(expected_real);

        if (verbose) begin
            $display("Test %0d", test_count);
            $display("  A  =  %h  (%e)", a_bf, a_real);
            $display("  B  =  %h  (%e)", b_bf, b_real);
            $display("  C  =  %h  (%e)", c_bf, c_real);
            $display("  Expected: %h (%e) = (%e * %e) + %e", exp_bf, expected_real, 
                     a_real, b_real, c_real);
        end

        a = a_bf;
        b = b_bf;
        c = c_bf;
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
    task static addition_only_tests;
        input bit verbose;
        begin
            test_count = 0;
            pass_count = 0;
            fail_count = 0;
            
            $display("\n========== ADDITION-ONLY TESTS (a*1 + c) ==========");
            
            // These tests effectively test addition: a*1 + c = a + c
            test_add(1.212, 1.0, 3.11, verbose);        // 1.212 + 3.11
            test_add(-2.0, 1.0, 3.11, verbose);         // -2.0 + 3.11
            test_add(3.0, 1.0, -3.11, verbose);         // 3.0 - 3.11
            test_add(0.0, 1.0, 0.0, verbose);           // 0 + 0
            test_add(1.5, 1.0, 0.0, verbose);           // 1.5 + 0
            test_add(0.0, 1.0, 2.75, verbose);          // 0 + 2.75
            test_add(0.0, 1.0, -0.0, verbose);          // 0 + -0
            test_add(-0.0, 1.0, 0.0, verbose);          // -0 + 0
            test_add(-0.0, 1.0, -0.0, verbose);         // -0 + -0
            
            // Edge cases for addition
            test_add(1.0e-40, 1.0, 2.0e-40, verbose);   // Denormal addition
            test_add(3.4e38, 1.0, 3.4e38, verbose);     // Overflow addition
            test_add(-3.4e38, 1.0, -3.4e38, verbose);   // Negative overflow
            test_add(1.0e-40, 1.0, -1.0e-40, verbose);  // Denormal cancellation
            
            // Special values
            test_add($bitstoreal(16'h7F80), 1.0, 1.0, verbose);    // Inf + 1
            test_add($bitstoreal(16'hFF80), 1.0, 1.0, verbose);    // -Inf + 1
            test_add($bitstoreal(16'h7FC0), 1.0, 1.0, verbose);    // NaN + 1
            test_add(1.0, 1.0, $bitstoreal(16'h7FC0), verbose);    // 1 + NaN
            
            // Boundary values
            test_add($bitstoreal(16'h7F7F), 1.0, 1.0, verbose);    // Max normal + 1
            test_add($bitstoreal(16'h0080), 1.0, $bitstoreal(16'h0080), verbose); // Min normal + Min normal
            test_add($bitstoreal(16'h0001), 1.0, $bitstoreal(16'h0001), verbose); // Min denormal + Min denormal
            
            // Rounding cases for addition
            test_add(1.0, 1.0, 1.0e-3, verbose);        // 1 + 0.001
            test_add(1.0, 1.0, 1.0e-4, verbose);        // 1 + 0.0001
            test_add(1.0, 1.0, 1.0e-5, verbose);        // 1 + 0.00001
            
            // Cancellation cases
            test_add(1.0000001e10, 1.0, -1.0e10, verbose);
            test_add(1.000001e5, 1.0, -1.0e5, verbose);
            test_add(1.0001, 1.0, -1.0, verbose);
            test_add(1.5, 1.0, -1.5, verbose);
            test_add(3.14159, 1.0, -3.14159, verbose);
            
            $display("\n========== ADDITION-ONLY TESTS SUMMARY ==========");
            $display("Test count: %0d", test_count);
            $display("Pass count: %0d", pass_count);
            $display("Fail count: %0d", fail_count);
            $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static multiplication_only_tests;
        input bit verbose;
        begin
            test_count = 0;
            pass_count = 0;
            fail_count = 0;
            
            $display("\n========== MULTIPLICATION-ONLY TESTS (a*b + 0) ==========");
            
            // These tests effectively test multiplication: a*b + 0 = a * b
            test_add(1.212, 3.11, 0.0, verbose);        // 1.212 * 3.11
            test_add(-2.0, 3.11, 0.0, verbose);         // -2.0 * 3.11
            test_add(3.0, -3.11, 0.0, verbose);         // 3.0 * -3.11
            test_add(0.0, 0.0, 0.0, verbose);           // 0 * 0
            test_add(1.5, 0.0, 0.0, verbose);           // 1.5 * 0
            test_add(0.0, 2.75, 0.0, verbose);          // 0 * 2.75
            
            // Basic multiplication cases
            test_add(2.0, 3.0, 0.0, verbose);           // 2 * 3 = 6
            test_add(0.5, 4.0, 0.0, verbose);           // 0.5 * 4 = 2
            test_add(-2.0, -3.0, 0.0, verbose);         // -2 * -3 = 6
            test_add(-2.0, 3.0, 0.0, verbose);          // -2 * 3 = -6
            
            // Edge cases for multiplication
            test_add(1.0e-20, 2.0e-20, 0.0, verbose);   // Denormal multiplication
            test_add(3.4e19, 3.4e19, 0.0, verbose);     // Overflow multiplication
            test_add(-3.4e19, 3.4e19, 0.0, verbose);    // Negative * Positive overflow
            test_add(-3.4e19, -3.4e19, 0.0, verbose);   // Negative * Negative overflow
            
            // Special values
            test_add($bitstoreal(16'h7F80), 2.0, 0.0, verbose);    // Inf * 2
            test_add($bitstoreal(16'hFF80), 2.0, 0.0, verbose);    // -Inf * 2
            test_add(2.0, $bitstoreal(16'h7F80), 0.0, verbose);    // 2 * Inf
            test_add(2.0, $bitstoreal(16'hFF80), 0.0, verbose);    // 2 * -Inf
            test_add($bitstoreal(16'h7FC0), 2.0, 0.0, verbose);    // NaN * 2
            test_add(2.0, $bitstoreal(16'h7FC0), 0.0, verbose);    // 2 * NaN
            
            // Multiplication with zero
            test_add($bitstoreal(16'h7F80), 0.0, 0.0, verbose);    // Inf * 0 (should be NaN)
            test_add($bitstoreal(16'hFF80), 0.0, 0.0, verbose);    // -Inf * 0 (should be NaN)
            test_add(0.0, $bitstoreal(16'h7F80), 0.0, verbose);    // 0 * Inf (should be NaN)
            test_add(0.0, $bitstoreal(16'hFF80), 0.0, verbose);    // 0 * -Inf (should be NaN)
            
            // Boundary values
            test_add($bitstoreal(16'h7F7F), 2.0, 0.0, verbose);    // Max normal * 2 (overflow)
            test_add($bitstoreal(16'h7F7F), 0.5, 0.0, verbose);    // Max normal * 0.5
            test_add($bitstoreal(16'h0080), 2.0, 0.0, verbose);    // Min normal * 2
            test_add($bitstoreal(16'h0080), 0.5, 0.0, verbose);    // Min normal * 0.5 (denormal)
            test_add($bitstoreal(16'h0001), 2.0, 0.0, verbose);    // Min denormal * 2
            test_add($bitstoreal(16'h0001), 0.5, 0.0, verbose);    // Min denormal * 0.5 (underflow)
            
            // Power of two multiplications (exact)
            test_add(1.0, 2.0, 0.0, verbose);           // 1 * 2 = 2
            test_add(2.0, 4.0, 0.0, verbose);           // 2 * 4 = 8
            test_add(4.0, 8.0, 0.0, verbose);           // 4 * 8 = 32
            test_add(0.5, 0.5, 0.0, verbose);           // 0.5 * 0.5 = 0.25
            test_add(0.25, 0.25, 0.0, verbose);         // 0.25 * 0.25 = 0.0625
            
            // Rounding cases for multiplication
            test_add(1.0001, 1.0001, 0.0, verbose);     // 1.0001² (requires rounding)
            test_add(1.00001, 1.00001, 0.0, verbose);   // 1.00001²
            test_add(1.000001, 1.000001, 0.0, verbose); // 1.000001²
            
            // Magnitude difference in multiplication
            test_add(1.0e10, 1.0e-10, 0.0, verbose);    // Large * Small
            test_add(1.0e-10, 1.0e10, 0.0, verbose);    // Small * Large
            test_add(1.0e20, 1.0e-20, 0.0, verbose);    // Very large * Very small
            test_add(1.0e-20, 1.0e20, 0.0, verbose);    // Very small * Very large
            
            $display("\n========== MULTIPLICATION-ONLY TESTS SUMMARY ==========");
            $display("Test count: %0d", test_count);
            $display("Pass count: %0d", pass_count);
            $display("Fail count: %0d", fail_count);
            $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static basic_tests;
        input bit verbose;
        begin
        test_count = 0;
        pass_count = 0;
        fail_count = 0;
        // Basic FMA operations
        test_add(1.212, 3.11, 0.0, verbose);      // a*b + 0
        test_add(-2.0, 3.11, 0.0, verbose);       // negative a
        test_add(3.0, -3.11, 0.0, verbose);       // negative b
        test_add(0.0, 0.0, 0.0, verbose);         // all zeros
        test_add(1.5, 0.0, 0.0, verbose);         // multiply by zero
        test_add(0.0, 2.75, 0.0, verbose);        // multiply by zero
        test_add(1.0, 2.0, 3.0, verbose);         // 1*2 + 3 = 5
        test_add(2.0, 3.0, -4.0, verbose);        // 2*3 - 4 = 2
        test_add(-1.0, -1.0, -1.0, verbose);      // -1*-1 -1 = 0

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
        test_add(1.0e-20, 2.0e-20, 0.0, verbose);
        test_add(1.17549435e-19, 1.0e-20, 0.0, verbose);

        // Overflow cases (multiply then add)
        test_add(3.4e19, 3.4e19, 0.0, verbose);    // product might overflow
        test_add(-3.4e19, -3.4e19, 0.0, verbose);
        test_add(1.0e19, 1.0e19, 0.0, verbose);

        // Underflow cases
        test_add(1.0e-20, 1.0e-20, 0.0, verbose);  // product underflow
        test_add(1.0e-19, 1.0e-19, 0.0, verbose);

        // Special IEEE values
        test_add(0.0, 1.0, 0.0, verbose);
        test_add(1.0, 0.0, $bitstoreal(16'h7F80), verbose); // 0 + Inf
        test_add(1.0, 0.0, $bitstoreal(16'hFF80), verbose); // 0 - Inf
        test_add($bitstoreal(16'h7F80), 1.0, 0.0, verbose); // Inf * 1 + 0
        test_add($bitstoreal(16'hFF80), 1.0, 0.0, verbose); // -Inf * 1 + 0
        test_add($bitstoreal(16'h7F80), $bitstoreal(16'h7F80), 0.0, verbose); // Inf * Inf
        test_add($bitstoreal(16'hFF80), $bitstoreal(16'hFF80), 0.0, verbose); // -Inf * -Inf
        test_add($bitstoreal(16'h7F80), $bitstoreal(16'hFF80), 0.0, verbose); // Inf * -Inf

        // NaN tests
        test_add($bitstoreal(16'h7FC0), 1.0, 0.0, verbose);  // NaN * 1 + 0
        test_add(1.0, $bitstoreal(16'h7FC0), 0.0, verbose);  // 1 * NaN + 0
        test_add(1.0, 1.0, $bitstoreal(16'h7FC0), verbose);  // 1*1 + NaN
        test_add($bitstoreal(16'h7FC0), $bitstoreal(16'h7FC0), 0.0, verbose); // NaN * NaN

        // Boundary values
        test_add($bitstoreal(16'h7F7F), 1.0, 0.0, verbose);         // Max normal * 1
        test_add(1.0, $bitstoreal(16'h7F7F), 0.0, verbose);         // 1 * Max normal
        test_add($bitstoreal(16'h0080), $bitstoreal(16'h0080), 0.0, verbose); // Min normal * Min normal
        test_add($bitstoreal(16'h0001), $bitstoreal(16'h0001), 0.0, verbose); // Min denormal * Min denormal

        $display("\n========== EDGE CASE TESTS SUMMARY ==========");
        $display("Test count: %0d", test_count);
        $display("Pass count: %0d", pass_count);
        $display("Fail count: %0d", fail_count);
        $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static cancellation_tests;
        input bit verbose;
        begin
        test_count = 0;
        pass_count = 0;
        fail_count = 0;

        // FMA cancellation: a*b + c where a*b ≈ -c
        test_add(1.0000001e5, 1.0e5, -1.0000001e10, verbose);  // (1.0000001e5 * 1e5) - 1.0000001e10
        test_add(1.000001e3, 1.0e3, -1.000001e6, verbose);     // Medium scale cancellation
        test_add(1.0001, 1.0, -1.0001, verbose);               // Small cancellation

        // Exact cancellation to zero
        test_add(1.5, 2.0, -3.0, verbose);       // 1.5*2 - 3 = 0
        test_add(3.14159, 2.0, -6.28318, verbose); // π*2 - 2π = 0

        // Cancellation with denormals
        test_add(1.0e-20, 1.0e-20, -1.0e-40, verbose);  // Product is denormal
        test_add(1.0e-19, 1.0e-19, -0.9999e-38, verbose); // Partial cancellation

        $display("\n========== CANCELLATION TESTS SUMMARY ==========");
        $display("Test count: %0d", test_count);
        $display("Pass count: %0d", pass_count);
        $display("Fail count: %0d", fail_count);
        $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static rounding_tests;
        input bit verbose;
        begin
        test_count = 0;
        pass_count = 0;
        fail_count = 0;
        if (verbose) begin
            $display("\n========== ROUNDING TESTS ==========");
        end

        // Tests that require rounding in multiply or add
        test_add(1.0, 1.0e-3, 0.0, verbose);
        test_add(1.0, 1.0e-4, 0.0, verbose);
        test_add(1.0, 1.0e-5, 0.0, verbose);

        // Rounding near boundaries
        test_add(1.999999, 1.0, 0.000001, verbose);
        test_add(2.000001, 1.0, -0.000001, verbose);

        // Tie cases (round to nearest even)
        test_add(1.5, 1.0, 0.5, verbose);
        test_add(2.5, 1.0, 0.5, verbose);

        $display("\n========== ROUNDING TESTS SUMMARY ==========");
        $display("Test count: %0d", test_count);
        $display("Pass count: %0d", pass_count);
        $display("Fail count: %0d", fail_count);
        $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static random_tests;
        input integer num_tests;
        input bit verbose;
        integer i;
        reg [15:0] a_bf, b_bf, c_bf;
        real a_real, b_real, c_real;
        integer seed = 123456789;
        begin
        test_count = 0;
        pass_count = 0;
        fail_count = 0;

        for (i = 0; i < num_tests; i++) begin
            a_bf = $random(seed);
            b_bf = $random(seed);
            c_bf = $random(seed);

            a_real = bf16_to_real(a_bf);
            b_real = bf16_to_real(b_bf);
            c_real = bf16_to_real(c_bf);

            test_add(a_real, b_real, c_real, verbose);
        end

        $display("\n========== RANDOM TESTS SUMMARY ==========");
        $display("Test count: %0d", test_count);
        $display("Pass count: %0d", pass_count);
        $display("Fail count: %0d", fail_count);
        $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static special_value_tests;
        input bit verbose;
        real special_values[6];
        integer i, j, k;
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

        // Test all combinations of a, b, c (a subset for speed)
        for (i = 0; i < 6; i++) begin
            for (j = 0; j < 6; j++) begin
                for (k = 0; k < 6; k += 2) begin  // Skip some c values for speed
                    test_add(special_values[i], special_values[j], special_values[k], verbose);
                end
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
            
            // Very large * very small + medium
            test_add(3.0e19, 3.0e19, 0.0, verbose);        // Large product
            test_add(-3.0e19, 3.0e19, 0.0, verbose);       // Negative large product
            
            // Large * moderate + small
            test_add(1.0e10, 1.0e10, 1.0, verbose);
            test_add(1.0e10, -1.0e10, 1.0, verbose);
            
            // Moderate * very small + medium
            test_add(1.0e5, 1.0e-5, 1.0, verbose);
            test_add(1.0e5, -1.0e-5, 1.0, verbose);
            
            // Numbers with many orders of magnitude difference
            test_add(1.0e10, 1.0e-10, 1.0, verbose);
            test_add(1.0e10, -1.0e-10, 1.0, verbose);
            
            // Gradual underflow series
            test_add(1.0e-19, 1.0e-19, 0.0, verbose);
            test_add(1.0e-20, 1.0e-20, 0.0, verbose);
            test_add(1.0e-21, 1.0e-21, 0.0, verbose);
            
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
            
            // Exact powers of two operations
            test_add(1.0, 2.0, 3.0, verbose);      // 1*2 + 3 = 5
            test_add(2.0, 2.0, 4.0, verbose);      // 2*2 + 4 = 8
            test_add(4.0, 4.0, 8.0, verbose);      // 4*4 + 8 = 24
            test_add(8.0, 8.0, 16.0, verbose);     // 8*8 + 16 = 80
            test_add(16.0, 16.0, 32.0, verbose);   // 16*16 + 32 = 288
            
            // Mixed powers of two with zero add
            test_add(1.0, 2.0, 0.0, verbose);
            test_add(2.0, 4.0, 0.0, verbose);
            test_add(4.0, 8.0, 0.0, verbose);
            test_add(8.0, 16.0, 0.0, verbose);
            
            // Negative powers of two
            test_add(-1.0, -2.0, 0.0, verbose);
            test_add(-2.0, -4.0, 0.0, verbose);
            test_add(-4.0, -8.0, 0.0, verbose);
            
            // Mixed signs
            test_add(1.0, -2.0, 0.0, verbose);
            test_add(2.0, -4.0, 0.0, verbose);
            test_add(-4.0, 8.0, 0.0, verbose);
            
            // Fractional powers of two (2^-n)
            test_add(0.5, 0.5, 0.0, verbose);
            test_add(0.25, 0.25, 0.0, verbose);
            test_add(0.125, 0.125, 0.0, verbose);
            test_add(0.0625, 0.0625, 0.0, verbose);
            
            $display("\n========== POWER-OF-TWO TESTS SUMMARY ==========");
            $display("Test count: %0d", test_count);
            $display("Pass count: %0d", pass_count);
            $display("Fail count: %0d", fail_count);
            $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    task static fma_specific_tests;
        input bit verbose;
        begin
            test_count = 0;
            pass_count = 0;
            fail_count = 0;
            
            $display("\n========== FMA-SPECIFIC TESTS ==========");
            
            // Fused operation advantage tests (less rounding error)
            test_add(1.0001, 1.0001, -1.00020001, verbose);  // Should be exact 0 with FMA
            test_add(1.0e10, 1.0e-10, -1.0, verbose);        // (1e10 * 1e-10) - 1 = 0
            
            // Multiply then add with intermediate rounding
            test_add(1.0, 2.0, 3.0, verbose);                // Simple FMA
            test_add(1.5, 2.5, 3.5, verbose);                // Non-integer FMA
            
            // Cases where FMA differs from separate multiply then add
            test_add(1.0, 1.0e-40, -1.0e-40, verbose);       // 1*tiny - tiny
            test_add(1.0e20, 1.0e-20, -1.0, verbose);        // Large*tiny - 1
            
            // FMA as multiply-accumulate
            test_add(2.0, 3.0, 4.0, verbose);                // MAC operation
            test_add(1.5, 2.0, -3.0, verbose);               // MAC with cancellation
            
            $display("\n========== FMA-SPECIFIC TESTS SUMMARY ==========");
            $display("Test count: %0d", test_count);
            $display("Pass count: %0d", pass_count);
            $display("Fail count: %0d", fail_count);
            $display("Pass rate:  %0.1f%%", (real'(pass_count)/real'(test_count))*100.0);
        end
    endtask

    initial begin
        $dumpfile("scripts/wave.vcd");
        $dumpvars(0, fmadd_tb);
        test_add(bf16_to_real(16'h3FC0), bf16_to_real(16'h4010), 0, 1);
        test_add(bf16_to_real(16'h4300), bf16_to_real(16'h3C80), 0, 1);
        test_add(bf16_to_real(16'h5300), bf16_to_real(16'h3C80), 0, 1);
        test_add(bf16_to_real(16'h2300), bf16_to_real(16'h3C80), 0, 1);
        addition_only_tests(0);
        multiplication_only_tests(0);
        basic_tests(0);
        edge_case_tests(0);
        cancellation_tests(0);
        rounding_tests(0);
        special_value_tests(0);
        magnitude_tests(0);
        power_of_two_tests(0);
        fma_specific_tests(0);
        random_tests(3000, 0);
        $finish;
    end

    // =========================================================================
    // DUT INSTANTIATION (FMA unit)
    // =========================================================================

    fmadd dut (
        .clk(clk),
        .rst_n(rst_n),
        .start_i(start),
        .bf_a_i(a),
        .bf_b_i(b),
        .bf_c_i(c),
        .result_o(result),
        .done_o(done)
    );

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

endmodule
