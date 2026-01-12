module fmadd (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        start_i,
    input  logic [15:0] bf_a_i, bf_b_i, bf_c_i,
    output logic [15:0] result_o,
    output logic        done_o
);
    // ============================================
    //  Input
    // ============================================
    // Sign
    wire       bf_a_sign     = bf_a_i[15];
    wire       bf_b_sign     = bf_b_i[15];
    wire       bf_mult_sign  = bf_a_sign + bf_b_sign;
    wire       bf_c_sign     = bf_c_i[15];

    // Exponent
    wire [7:0] exponent_a    = bf_a_i[14:7];
    wire [7:0] exponent_b    = bf_b_i[14:7];
    wire [7:0] exponent_c    = bf_c_i[14:7];

    // Mantissa
    wire [6:0] mantissa_a    = bf_a_i[6:0];
    wire [6:0] mantissa_b    = bf_b_i[6:0];
    wire [6:0] mantissa_c    = bf_c_i[6:0];

    // Pipeline registers delayed by 2 cycles
    reg        larger_expo_reg   [2];
    reg  [8:0] exponent_mult_reg [3];
    reg  [7:0] exponent_c_reg    [3];

    // 1 product is larger 0 input 3 is larger
    wire       larger_expo   = (exponent_mult_reg[0] > {1'b0, exponent_c_reg[0]});
    wire [8:0] exponent_diff = larger_expo ? (exponent_mult_reg[0] - exponent_c_reg[0])
                                           : (exponent_c_reg[0] - exponent_mult_reg[0]);

    reg  [1:0] sign_mult_reg;
    reg  [1:0] sign_c_reg;

    // ============================================
    //  Control
    // ============================================
    // stage shift control register

    reg  [3:0] step_ff;
    wire       align_stage     = step_ff[0];
    wire       add_stage       = step_ff[1];
    wire       normalize_stage = step_ff[2];
    wire       round_stage     = step_ff[3];

    // ============================================
    //  Special Case
    // ============================================
    // min exponent = 1, max = 254, bias = -126 to 127
    // wire mult_is_zero = (exponent_mult_reg[0] == 8'b00000000) && (mantissa_mult_q == 7'b0);
    // wire c_is_zero    = (exponent_c_reg[0] == 8'b00000000) && (mantissa_c_q == 7'b0);

    //not propogating nan inf properly check how it should be done

    wire mult_is_inf  = (exponent_mult_reg[0][7:0] == 8'b11111111 || exponent_mult_reg[0][8]) &&
                          !mult_is_nan && !sign_mult_reg[0];
    wire c_is_inf     = (exponent_c_reg[0] == 8'b11111111) && (mantissa_c_q == 7'b0) && !sign_c_reg[0];
    wire mult_is_ninf = (exponent_mult_reg[0][7:0] == 8'b11111111 || exponent_mult_reg[0][8]) &&
                          !mult_is_nan && sign_mult_reg[0];
    wire c_is_ninf    = (exponent_c_reg[0] == 8'b11111111) && (mantissa_c_q == 7'b0) && sign_c_reg[0];
    wire mult_is_deno = (exponent_mult_reg[0] == 9'b000000000); // && (mantissa_mult_q != 7'b0);
    wire c_is_deno    = (exponent_c_reg[0] == 8'b00000000); // && (mantissa_c_q != 7'b0);

    wire a_is_nan     = (exponent_a == 8'b11111111) && (mantissa_a != 7'b0);
    wire b_is_nan     = (exponent_b == 8'b11111111) && (mantissa_b != 7'b0);
    wire mult_is_nan  = a_is_nan_q && b_is_nan_q;
    wire c_is_nan     = (exponent_c_reg[0] == 8'b11111111) && (mantissa_c_q != 7'b0);

    // Output selection flags
    // wire output_is_mult = c_is_zero;
    // wire output_is_c    = mult_is_zero;
    wire output_is_inf  = (mult_is_inf || c_is_inf) && (!mult_is_ninf && !c_is_ninf);
    wire output_is_ninf = (mult_is_ninf || c_is_ninf) && (!mult_is_inf && !c_is_inf);
    wire output_is_nan  = (mult_is_nan || c_is_nan) || (mult_is_inf && c_is_ninf)
                       || (mult_is_ninf && c_is_inf);

    // Special output flags pipeline
    reg         a_is_nan_q;
    reg         b_is_nan_q;
    wire [2:0]  special_flags_w = {output_is_nan, output_is_ninf, output_is_inf};
    reg  [2:0]  special_flags_reg [3];

    // ===========================================================================
    // 4 Step BF Adder Registers
    // ===========================================================================
    // Step 1: Multiply
    reg  [13:0] mantissa_mult_q;
    reg  [6:0]  mantissa_c_q;

    // Step 2: Align
    reg  [15:0] extended_mult_q, extended_c_q;

    // Step 3: Sum
    reg  [15:0] sum_q;
    reg         sum_sign_q;

    // Step 4: Normalize
    reg  [18:0] unrounded_q;    // Format: {sign[18], exp[17:10], mant+GRS[9:0]}
    reg  [7:0]  position;       // Leading 1 position
    reg  [15:0] sticky_mask;
    wire [8:0]  shifted_sum = (position >= 9) ? sum_q >> (position - 9)
                                              : sum_q << (9 - position);

    // Step 5: Round
    wire least  = unrounded_q[3];
    wire guard  = unrounded_q[2];
    wire round  = unrounded_q[1];
    wire sticky = unrounded_q[0];

    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            step_ff <= 4'b0000;
        end
        else begin
            //step might be broken
            step_ff <= {step_ff[2:0], start_i};
            done_o  <= step_ff[3];
            a_is_nan_q <= a_is_nan;
            b_is_nan_q <= b_is_nan;

            special_flags_reg[0] <= special_flags_w;
            special_flags_reg[1] <= special_flags_reg[0];
            special_flags_reg[2] <= special_flags_reg[1];

            sign_mult_reg <= {sign_mult_reg[0], bf_mult_sign};
            sign_c_reg <= {sign_c_reg[0], bf_c_sign};

            larger_expo_reg[0] <= larger_expo;
            larger_expo_reg[1] <= larger_expo_reg[0];

            exponent_c_reg[0]  <= exponent_c;
            exponent_c_reg[1]  <= exponent_c_reg[0];
            exponent_c_reg[2]  <= exponent_c_reg[1];

            exponent_mult_reg[1]  <= exponent_mult_reg[0];
            exponent_mult_reg[2]  <= exponent_mult_reg[1];
            if(start_i) begin
                mantissa_mult_q       <= {1'b1, mantissa_a} * {1'b1, mantissa_b};
                exponent_mult_reg[0]  <= exponent_a + exponent_b - 127;
                mantissa_c_q <= mantissa_c;
            end

            if(align_stage) begin
                if(larger_expo) begin
                    extended_mult_q <= {1'b0, !mult_is_deno, mantissa_mult_q};
                    extended_c_q <= {1'b0, !c_is_deno, mantissa_c_q, 7'b0000000} >> exponent_diff;
                end
                else if(!larger_expo) begin
                    //shifts by 9 since thats how much bigger the extended reg is
                    extended_mult_q <= {1'b0, !mult_is_deno, mantissa_mult_q} >> exponent_diff;
                    extended_c_q <= {1'b0, !c_is_deno, mantissa_c_q, 7'b0000000};
                end

            end

            if(add_stage) begin
                if((!sign_mult_reg[1] && !sign_c_reg[1]) || (sign_mult_reg[1] && sign_c_reg[1])) begin
                    sum_q <= extended_mult_q + extended_c_q;
                    sum_sign_q <= sign_mult_reg[1];
                end
                else begin
                    sum_q <= extended_mult_q - extended_c_q;
                    if(extended_mult_q > extended_c_q)
                        sum_sign_q <= sign_mult_reg[1];
                    else if(extended_mult_q < extended_c_q)
                        sum_sign_q <= sign_c_reg[1];
                end
            end

            if(normalize_stage) begin
                if(sum_q == 16'b0) begin
                    unrounded_q[18] <= sum_sign_q;
                    unrounded_q[17:0] <= 18'b0;
                end
                else if(exponent_mult_reg[2][7:0] == 8'b0 && exponent_c_reg[2][7:0] == 8'b0) begin //adds deno
                    unrounded_q[18] <= sum_sign_q;
                    unrounded_q[17:10] <= {6'b0, sum_q[15:14]};
                    unrounded_q[9:3] <= sum_q[13:7];
                    unrounded_q[2:0] <= 3'b0;
                end
                else if(((larger_expo_reg[1]) ? (exponent_mult_reg[2][7:0] + position - 14) :
                                                (exponent_c_reg[2] + position - 14)) ==
                                                8'b11111111)
                begin
                    unrounded_q[18] <= sum_sign_q;
                    unrounded_q[17:10] <= (larger_expo_reg[1]) ?
                                            (exponent_mult_reg[2][7:0] + position - 14) :
                                            (exponent_c_reg[2] + position - 14);
                    unrounded_q[9:0] <= 10'b0;
                end
                else begin
                    //sign
                    unrounded_q[18] <= sum_sign_q;
                    //exponent
                    unrounded_q[17:10] <= (larger_expo_reg[1]) ?
                                            (exponent_mult_reg[2][7:0] + position - 14) :
                                            (exponent_c_reg[2] + position - 14);
                    //mantissa + gaurd + round + sticky;
                    unrounded_q[9:1] <= shifted_sum[8:0];
                    //sticky bit
                    unrounded_q[0]   <= |(sum_q & sticky_mask);
                end
            end

            if(round_stage) begin
                case(special_flags_reg[2])
                    3'b001: result_o <= {1'b0, 8'b11111111, 7'b0}; // output_is_inf
                    3'b010: result_o <= {1'b1, 8'b11111111, 7'b0}; // output_is_ninf
                    3'b100: result_o <= {1'b0, 8'b11111111, 7'b1111111}; // output_is_nan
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
