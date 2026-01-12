module fadd (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        start_i,
    input  logic [15:0] bf_num_a_i, bf_num_b_i,
    output logic [15:0] result_o,
    output logic        done_o
);
    // ============================================
    //  Input
    // ============================================
    // Sign
    wire       bf_a_sign     = bf_num_a_i[15];
    wire       bf_b_sign     = bf_num_b_i[15];

    // Exponent
    wire [7:0] exponent_a    = bf_num_a_i[14:7];
    wire [7:0] exponent_b    = bf_num_b_i[14:7];
    wire       a_is_larger   = (exponent_a > exponent_b);
    wire [7:0] exponent_diff = (exponent_a > exponent_b) ? (exponent_a - exponent_b)
                                                    : (exponent_b - exponent_a);

    // Mantissa
    wire [6:0] mantissa_a    = bf_num_a_i[6:0];
    wire [6:0] mantissa_b    = bf_num_b_i[6:0];

    // Pipeline registers delayed by 2 cycles
    reg        a_is_larger_reg [2];
    reg [7:0]  exponent_a_reg  [2];
    reg [7:0]  exponent_b_reg  [2];

    // ============================================
    //  Control
    // ============================================
    // stage shift control register
    reg  [2:0]  step_ff;
    wire        add_ff       = step_ff[0];
    wire        normalize_ff = step_ff[1];
    wire        round_ff     = step_ff[2];

    // ============================================
    //  Special Case
    // ============================================
    // min exponent = 1, max = 254, bias = -126 to 127
    // wire a_is_zero = (exponent_a == 8'b00000000) && (mantissa_a == 7'b0);
    // wire b_is_zero = (exponent_b == 8'b00000000) && (mantissa_b == 7'b0);

    wire a_is_inf  = (exponent_a == 8'b11111111) && (mantissa_a == 7'b0) && !bf_a_sign;
    wire b_is_inf  = (exponent_b == 8'b11111111) && (mantissa_b == 7'b0) && !bf_b_sign;
    wire a_is_ninf = (exponent_a == 8'b11111111) && (mantissa_a == 7'b0) && bf_a_sign;
    wire b_is_ninf = (exponent_b == 8'b11111111) && (mantissa_b == 7'b0) && bf_b_sign;

    wire a_is_deno = (exponent_a == 8'b00000000); // && (mantissa_a != 7'b0);
    wire b_is_deno = (exponent_b == 8'b00000000); // && (mantissa_b != 7'b0);

    wire a_is_nan  = (exponent_a == 8'b11111111) && (mantissa_a != 7'b0);
    wire b_is_nan  = (exponent_b == 8'b11111111) && (mantissa_b != 7'b0);

    // Output selection flags
    // wire output_is_a    = b_is_zero;
    // wire output_is_b    = a_is_zero && !b_is_zero;
    wire output_is_inf  = (a_is_inf || b_is_inf) && (!a_is_ninf && !b_is_ninf) && (!a_is_nan && !b_is_nan);
    wire output_is_ninf = (a_is_ninf || b_is_ninf) && (!a_is_inf && !b_is_inf) && (!a_is_nan && !b_is_nan);
    wire output_is_nan  = (a_is_nan || b_is_nan) || (a_is_inf && b_is_ninf)
                       || (a_is_ninf && b_is_inf);

    // Special output flags pipeline
    wire [2:0]  special_flags_w = {output_is_nan, output_is_ninf, output_is_inf};
    reg  [2:0]  special_flags_reg [3];

    // ===========================================================================
    // 4 Step BF Adder Registers
    // ===========================================================================
    // Step 1: Align
    reg  [15:0] extended_a_q, extended_b_q;

    // Step 2: Sum
    reg  [15:0] sum_q;
    reg         sum_sign_q;
    reg         bf_a_sign_q, bf_b_sign_q;

    // Step 3: Normalize
    reg  [18:0] unrounded_q;    // Format: {sign[18], exp[17:10], mant+GRS[9:0]}
    reg  [7:0]  position;         // Leading 1 position
    reg  [15:0] sticky_mask;
    wire [8:0]  shifted_sum = (position >= 9) ? sum_q >> (position - 9)
                                              : sum_q << (9 - position);

    // Step 4: Round
    wire least  = unrounded_q[3];
    wire guard  = unrounded_q[2];
    wire round  = unrounded_q[1];
    wire sticky = unrounded_q[0];

    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            step_ff <= 3'b000;
        end
        else begin
            step_ff <= {step_ff[1:0], start_i};
            done_o  <= step_ff[2];

            special_flags_reg[0] <= special_flags_w;
            special_flags_reg[1] <= special_flags_reg[0];
            special_flags_reg[2] <= special_flags_reg[1];

            bf_a_sign_q <= bf_a_sign;
            bf_b_sign_q <= bf_b_sign;

            a_is_larger_reg[0] <= a_is_larger;
            a_is_larger_reg[1] <= a_is_larger_reg[0];

            exponent_a_reg[0]  <= exponent_a;
            exponent_a_reg[1]  <= exponent_a_reg[0];

            exponent_b_reg[0]  <= exponent_b;
            exponent_b_reg[1]  <= exponent_b_reg[0];

            if(start_i) begin
                if(a_is_larger) begin
                    extended_a_q <= {1'b0, !a_is_deno, mantissa_a, 7'b0000000};
                    extended_b_q <= {1'b0, !b_is_deno, mantissa_b, 7'b0000000} >> exponent_diff;
                end
                else if(!a_is_larger) begin
                    //shifts by 9 since thats how much bigger the extended reg is
                    extended_a_q <= {1'b0, !a_is_deno, mantissa_a, 7'b0000000} >> exponent_diff;
                    extended_b_q <= {1'b0, !b_is_deno, mantissa_b, 7'b0000000};
                end

            end

            if(add_ff) begin
                if((!bf_a_sign_q && !bf_b_sign_q) || (bf_a_sign_q && bf_b_sign_q)) begin
                    sum_q <= extended_a_q + extended_b_q;
                    sum_sign_q <= bf_a_sign_q;
                end
                else begin
                    sum_q <= extended_a_q - extended_b_q;
                    if(extended_a_q > extended_b_q)
                        sum_sign_q <= bf_a_sign_q;
                    else if(extended_a_q < extended_b_q)
                        sum_sign_q <= bf_b_sign_q;
                end
            end

            if(normalize_ff) begin
                if(sum_q == 16'b0) begin
                    unrounded_q[18] <= sum_sign_q;
                    unrounded_q[17:0] <= 18'b0;
                end
                else if(exponent_a_reg[1] == 8'b0 && exponent_b_reg[1] == 8'b0) begin
                    unrounded_q[18] <= sum_sign_q;
                    unrounded_q[17:10] <= {6'b0, sum_q[15:14]};
                    unrounded_q[9:3] <= sum_q[13:7];
                    unrounded_q[2:0] <= 3'b0;
                end
                else if(((a_is_larger_reg[1]) ? (exponent_a_reg[1] + position - 14) :
                                                (exponent_b_reg[1] + position - 14)) ==
                                                8'b11111111)
                begin
                    unrounded_q[18] <= sum_sign_q;
                    unrounded_q[17:10] <= (a_is_larger_reg[1]) ?
                                            (exponent_a_reg[1] + position - 14) :
                                            (exponent_b_reg[1] + position - 14);
                    unrounded_q[9:0] <= 10'b0;
                end
                else begin
                    //sign
                    unrounded_q[18] <= sum_sign_q;
                    //exponent
                    unrounded_q[17:10] <= (a_is_larger_reg[1]) ?
                                            (exponent_a_reg[1] + position - 14) :
                                            (exponent_b_reg[1] + position - 14);
                    //mantissa + gaurd + round + sticky;
                    unrounded_q[9:1] <= shifted_sum[8:0];
                    //sticky bit
                    unrounded_q[0]   <= |(sum_q & sticky_mask);
                end
            end

            if(round_ff) begin
                case(special_flags_reg[2])
                    3'b001: result_o <= {1'b0, 8'b11111111, 7'b0}; //output_is_inf
                    3'b010: result_o <= {1'b1, 8'b11111111, 7'b0}; //output_is_ninf
                    3'b100: result_o <= {1'b0, 8'b11111111, 7'b1000000}; //output_is_nan
                    default: begin //default case no special
                        result_o[15]   <= unrounded_q[18];
                        if(unrounded_q[9:3] == 7'b1111111 && (guard && (round || sticky || least))) begin
                            result_o[14:7] <= unrounded_q[17:10] + 1;
                            result_o[6:0]  <= 7'b0000000;
                        end
                        else begin
                            result_o[14:7] <= unrounded_q[17:10];
                            if(guard == 1'b1) begin
                                if(round || sticky || least) begin
                                    result_o[6:0] <= unrounded_q[9:3] + 1'b1;
                                end
                            end
                            else begin
                                result_o[6:0] <= unrounded_q[9:3];
                            end
                        end
                    end
                endcase
            end
        end
    end

    always_comb begin
        casez (sum_q)
            // Format: position = MSB position, sticky_mask = bits below extraction range
            16'b1???????????????: begin position = 15; sticky_mask = 16'b0000000000111111; end
            16'b01??????????????: begin position = 14; sticky_mask = 16'b0000000000011111; end
            16'b001?????????????: begin position = 13; sticky_mask = 16'b0000000000001111; end
            16'b0001????????????: begin position = 12; sticky_mask = 16'b0000000000000111; end
            16'b00001???????????: begin position = 11; sticky_mask = 16'b0000000000000011; end
            16'b000001??????????: begin position = 10; sticky_mask = 16'b0000000000000001; end
            16'b0000001?????????: begin position = 9;  sticky_mask = 16'b0000000000000000; end
            16'b00000001????????: begin position = 8;  sticky_mask = 16'b0000000000000000; end
            16'b000000001???????: begin position = 7;  sticky_mask = 16'b0000000000000000; end
            16'b0000000001??????: begin position = 6;  sticky_mask = 16'b0000000000000000; end
            16'b00000000001?????: begin position = 5;  sticky_mask = 16'b0000000000000000; end
            16'b000000000001????: begin position = 4;  sticky_mask = 16'b0000000000000000; end
            16'b0000000000001???: begin position = 3;  sticky_mask = 16'b0000000000000000; end
            16'b00000000000001??: begin position = 2;  sticky_mask = 16'b0000000000000000; end
            16'b000000000000001?: begin position = 1;  sticky_mask = 16'b0000000000000000; end
            16'b0000000000000001: begin position = 0;  sticky_mask = 16'b0000000000000000; end
            default: begin position = 16; sticky_mask = 16'b0; end
        endcase
        // assert((special_flags_reg[0] == 5'b00000) ||
        // (special_flags_reg[0] == 5'b00001) ||
        // (special_flags_reg[0] == 5'b00010) ||
        // (special_flags_reg[0] == 5'b00100) ||
        // (special_flags_reg[0] == 5'b01000) ||
        // (special_flags_reg[0] == 5'b10000));
    end
endmodule
