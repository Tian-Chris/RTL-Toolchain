package bf16_functions_pkg;
    // =========================================================================
    //   Functions
    // =========================================================================

    function automatic real bf16_to_real;
        input [15:0] bf16;
        reg          sign;
        reg signed [7:0]  exponent;
        reg   [6:0]       mantissa;
        real              real_result;
        reg signed [7:0]  bias = 127;
        real              power;
    begin

        sign     = bf16[15];
        exponent = bf16[14:7];
        mantissa = bf16[6:0];
        power = 2.0 ** (exponent - bias);

        if (exponent == 8'hFF) begin
            // inf
            if (mantissa == 0) begin
                real_result = sign ?  -1.0/0.0 : 1.0/0.0;
            end
            // NaN
            else begin
                real_result = 0.0/0.0;
            end
        end
        else if (exponent == 0) begin
            // 0
            if (mantissa == 0) begin
                real_result = 0.0;
                if (sign) real_result = -real_result;
            end
            // Denormal
            else begin
                real_result = (sign ? -1.0 : 1.0) * (mantissa / 128.0) * (2.0 ** -126);
            end
        end
        else begin
            // Normal 2^{exp-127} × 1.mantissa
            real_result = (sign ? -1.0 : 1.0) * (1.0 + (mantissa / 128.0)) * (2.0 ** (exponent - bias));
        end
        return real_result;
    end
    endfunction

    function automatic [15:0] real_to_bf16;
        input real value;
        reg sign;
        real abs_val;
        integer exponent;
        integer mantissa_int;
        real mantissa_val;
        reg [7:0] exp_field;
        reg [63:0] value_bits;
    begin

        value_bits = $realtobits(value);

        if (value_bits[62:52] == 11'h7FF && value_bits[51:0] != 0) begin
            return 16'h7FC0;
        end

        sign = (value < 0.0) || (value == 0.0 && $realtobits(value) != 0.0);
        abs_val = sign ? -value : value;

        // zero
        if (abs_val == 0.0) begin
            return {sign, 15'b0};
        end

        // inf
        if (abs_val >= (2.0 ** 128) * (2.0 - 2.0 ** -7)) begin
            return {sign, 8'hFF, 7'h00};
        end

        // zero
        if (abs_val < (2.0 ** -133)) begin
            return {sign, 8'h00, 7'h00};
        end

        // deno
        if (abs_val < (2.0 ** -126)) begin
            exp_field = 8'h00;
            mantissa_val = abs_val * (2.0 ** 133);
            mantissa_int = mantissa_val;
            if (mantissa_int > 127) mantissa_int = 127;
        end
        else begin
            exponent = 0;
            if (abs_val >= 1.0) begin
                while (abs_val >= 2.0 && exponent < 127) begin
                    abs_val = abs_val / 2.0;
                    exponent = exponent + 1;
                end
            end
            else begin
                while (abs_val < 1.0 && exponent > -126) begin
                    abs_val = abs_val * 2.0;
                    exponent = exponent - 1;
                end
            end

            mantissa_val = (abs_val - 1.0) * 128.0;
            mantissa_int = mantissa_val;

            if ((mantissa_val - mantissa_int) >= 0.5) begin
                mantissa_int = mantissa_int + 1;
            end

            if (mantissa_int >= 128) begin
                mantissa_int = 0;
                exponent = exponent + 1;
            end

            exp_field = exponent + 127;

            // inf
            if (exponent > 127) begin
                return {sign, 8'hFF, 7'h00};
            end
        end

        return {sign, exp_field, mantissa_int[6:0]};
    end
    endfunction

    function automatic real abs_real;
        input real value;
    begin
        abs_real = (value < 0.0) ? -value : value;
        return abs_real;
    end
    endfunction

    // =====================
    //    Functions Tests
    // =====================
    task static bf16_functions_test;
        begin
            real test_val;

            $display("========================================");
            $display("        BF16 ROUND-TRIP TESTS           ");
            $display("========================================");

            // ==================== SPECIAL VALUES ====================
            $display("SPECIAL VALUES:");
            $display("---------------");

            // NaN
            test_val = 0.0 / 0.0;
            $display("NaN test:");
            test_roundtrip(test_val);

            // Infinity
            test_val = 1.0 / 0.0;
            $display("+Inf test:");
            test_roundtrip(test_val);

            test_val = -1.0 / 0.0;
            $display("-Inf test:");
            test_roundtrip(test_val);

            // Zeros
            $display("Zero tests:");
            test_roundtrip(0.0);
            test_roundtrip(-0.0);

            // ==================== CRITICAL VALUES ====================
            $display("CRITICAL VALUES:");
            $display("----------------");

            // Smallest normal
            test_val = 2.0 ** -126;
            $display("Smallest normal (2^-126):");
            test_roundtrip(test_val);

            // Largest normal  
            test_val = (2.0 - (2.0 ** -7)) * (2.0 ** 127);
            $display("Largest normal:");
            test_roundtrip(test_val);

            // Denormal
            test_val = (2.0 ** -126) * 0.5;
            $display("Denormal (0.5×2^-126):");
            test_roundtrip(test_val);

            // ==================== COMMON VALUES ====================
            $display("COMMON VALUES:");
            $display("--------------");

            test_roundtrip(1.0);
            test_roundtrip(-1.0);
            test_roundtrip(1.5);
            test_roundtrip(0.5);
            test_roundtrip(2.0);
            test_roundtrip(-2.0);
            test_roundtrip(0.25);
            test_roundtrip(0.75);
            test_roundtrip(0.1);
            test_roundtrip(-0.1);

            // ==================== POWERS OF TWO ====================
            $display("POWERS OF TWO (exact in binary):");
            $display("--------------------------------");

            for (int i = -5; i <= 5; i++) begin
                test_val = 2.0 ** i;
                $display("2^%0d:", i);
                test_roundtrip(test_val);
            end

            // ==================== RANDOM VALUES ====================
            $display("RANDOM VALUES IN BF16 RANGE:");
            $display("----------------------------");

            for (int i = 0; i < 5; i++) begin
                // Random positive values
                test_val = $itor($urandom_range(1, 10000)) / 1000.0;
                $display("Random positive %0d:", i+1);
                test_roundtrip(test_val);

                // Random negative values
                test_val = -$itor($urandom_range(1, 10000)) / 1000.0;
                $display("Random negative %0d:", i+1);
                test_roundtrip(test_val);
            end

            // ==================== NEAR BOUNDARY ====================
            $display("NEAR BOUNDARY VALUES:");
            $display("---------------------");

            // Just above smallest normal
            test_val = 2.0 ** -126 * 1.01;
            $display("Just above smallest normal:");
            test_roundtrip(test_val);

            // Just below largest normal
            test_val = (2.0 - (2.0 ** -7)) * (2.0 ** 127) * 0.99;
            $display("Just below largest normal:");
            test_roundtrip(test_val);

            // Just above denormal threshold
            test_val = 2.0 ** -126 * 0.99;
            $display("Just above denormal threshold:");
            test_roundtrip(test_val);

            $display("========================================");
            $display("           TESTS COMPLETE              ");
            $display("========================================");
        end
    endtask

    task static test_roundtrip;
        input real value;
        real roundtrip_val, error_val;
        reg [15:0] bf16_val;
    begin
        real rel_error = error_val / value;
        bf16_val = real_to_bf16(value);
        roundtrip_val = bf16_to_real(bf16_val);
        error_val = value - roundtrip_val;

        $display("  Input:    %e", value);
        $display("  -> BF16:  %h", bf16_val);
        $display("  -> Back:  %e", roundtrip_val);
        $display("  Error:    %e", error_val);
        $display("  Rel err:  %.4f%% \n", rel_error * 100.0);
    end
    endtask
endpackage
