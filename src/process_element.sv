module process_element #(parameter int DATA_WIDTH = 16, parameter int FMA_PIPE = 5) (
    input  logic clk,
    input  logic rst_n,
    input  logic                  stop_weight_i,
    input  logic                  clear_all_i,

    //=========
    //  North
    //=========
    input  logic [DATA_WIDTH-1:0] weight_i,
    input  logic                  weight_enable_i,

    //=========
    //  East
    //=========
    output logic [DATA_WIDTH-1:0] activation_o,
    output logic                  activation_enable_o,
    output logic                  end_signal_o,
    input  logic [DATA_WIDTH-1:0] data_i,
    input  logic                  data_valid_i,

    //=========
    //  South
    //=========
    output logic [DATA_WIDTH-1:0] weight_o,
    output logic                  weight_enable_o,

    //=========
    //  West
    //=========
    input  reg   [DATA_WIDTH-1:0] activation_i,
    input  logic                  activation_enable_i,
    input  logic                  end_signal_i,
    output logic [DATA_WIDTH-1:0] data_o,
    output logic                  data_valid_o

    );
    //---------------------------------------------------------------
    // Datapath Registers
    //---------------------------------------------------------------

    reg [DATA_WIDTH-1:0] accumulator [FMA_PIPE+1];
    //logic [DATA_WIDTH-1:0] mult_input_c;
    reg [DATA_WIDTH-1:0] addr_output [FMA_PIPE+1];
    wire [DATA_WIDTH-1:0] mult_output;
    reg [DATA_WIDTH-1:0] weight_stored;
    reg                  finished_running;

    logic [DATA_WIDTH-1:0] adder_input_a [FMA_PIPE+1];
    logic [DATA_WIDTH-1:0] adder_input_b [FMA_PIPE+1];
    logic addr_start [FMA_PIPE+1];
    logic addr_end_signal [FMA_PIPE+1];
    logic addr_end_signal0_q;

    logic mult_done;
    int   cycle;
    int   cycle_minus_one;

    reg   start;

    reg [DATA_WIDTH-1:0] weight_used;
    reg [DATA_WIDTH-1:0] activation_clked;

    localparam integer TREE_DEPTH = $clog2(FMA_PIPE + 1);
    logic [FMA_PIPE-1:0] tree_state_counter;
    logic tree_done;
    logic [FMA_PIPE:0] tree_shift_carry;

    //---------------------------------------------------------------
    // Multiplier and Pipe
    //---------------------------------------------------------------
    fmadd fma_unit (
        .clk(clk),
        .rst_n(rst_n),
        .start_i(start),
        .bf_a_i(activation_clked),
        .bf_b_i(weight_used),
        .bf_c_i(accumulator[cycle_minus_one]),
        .result_o(mult_output),
        .done_o(mult_done)
    );
    //bf16 5 cycles input to output

    // Waits for final mult to finish before begining accumulator add
    pipeline #(.WIDTH(1), .DEPTH(FMA_PIPE)) end_pipe (
        .clk(clk),
        .rst_n(rst_n),
        .valid_in(1),
        .data_in(end_signal_i),
        .valid_out(),
        .data_out(finished_running)
    );

    //---------------------------------------------------------------
    // ADDERS
    //---------------------------------------------------------------
    genvar a;
        generate
            for(a = 0; a <= FMA_PIPE; a++) begin : g_adders
                // ====== float16 adder ======
                fadd adder (
                    .clk(clk),
                    .rst_n(rst_n),
                    .start_i(addr_start[a]),
                    .bf_num_a_i(adder_input_a[a]),
                    .bf_num_b_i(adder_input_b[a]),
                    .result_o(addr_output[a]),
                    .done_o(addr_end_signal[a])
                );
                //5 cycles 6 addrs
            end
        endgenerate

    //---------------------------------------------------------------
    // FSM
    //---------------------------------------------------------------
    typedef enum logic [3:0] {
        IDLE        = 4'b0000,
        TREE_START  = 4'b0001,
        TREE        = 4'b0010,
        OUT_ACC     = 4'b0100,
        OUT_FOR     = 4'b1000
    } state_t;
    state_t state, next_state;

    // next-state logic
    always_comb begin
        next_state = state;
        // mult_input_c = mult_done ? mult_output : accumulator[cycle];
        case (state)
            IDLE:
                if (finished_running) next_state = TREE_START;
            TREE_START:
                next_state = TREE;
            TREE:
                if (tree_done) next_state = OUT_ACC;
            OUT_ACC: next_state = OUT_FOR;
            OUT_FOR: if (!data_valid_i) next_state = IDLE;
            default: next_state = IDLE;
        endcase
    end

    //---------------------------------------------------------------
    // DATAPATH
    //---------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            for (int j = 0; j <= FMA_PIPE; j++) begin
                accumulator[j]   <= 0;
                addr_start[j]    <= 0;
                adder_input_a[j] <= 0;
                adder_input_b[j] <= 0;
            end
            data_valid_o      <= 0;
            weight_enable_o   <= 0;
            activation_enable_o <= 0;
            end_signal_o      <= 0;
            cycle             <= 0;
            cycle_minus_one    <= FMA_PIPE;
            state             <= IDLE;
        end
        else begin
            //if(clear_all_i)
            // for (int j = 0; j <= FMA_PIPE; j++) begin
            //     addr_start[j]    <= 0;
            //     adder_input_a[j] <= 0;
            //     adder_input_b[j] <= 0;
            //     accumulator[j]   <= addr_end_signal[j] ? addr_output[j] : accumulator[j];
            // end
            state <= next_state;
            case(state)
                IDLE: begin
                    start <=  weight_enable_i && activation_enable_i;
                    weight_stored <= weight_i;
                    activation_clked <= activation_i;
                    if (stop_weight_i) begin
                        weight_used <= weight_stored;
                    end else begin
                        weight_used <= weight_i;
                    end
                    activation_o        <= activation_i;
                    weight_enable_o     <= weight_enable_i;
                    activation_enable_o <= activation_enable_i;
                    end_signal_o        <= end_signal_i;
                    weight_o            <= weight_i;
                    if (mult_done) begin
                        //to reduce path length
                        cycle <= (cycle == (FMA_PIPE)) ? 0 : cycle + 1;
                        cycle_minus_one <= cycle;
                        accumulator[cycle] <= mult_output;
                    end
                end
                TREE_START: begin
                    tree_state_counter <= 0;
                    // FIXED: Use constant expression for loop
                    for (int i = 0; i < ((FMA_PIPE + 1)/2); i++) begin
                        adder_input_a[i] <= accumulator[2*i];
                        if ((FMA_PIPE + 1) >= 2 * i + 1) begin
                            adder_input_b[i] <= accumulator[2*i + 1];
                        end else begin
                            adder_input_b[i] <= 0;
                        end
                        addr_start[i] <= 1;
                    end
                end
                TREE: begin
                    addr_end_signal0_q <= addr_end_signal[0];
                    if (addr_end_signal[0]) begin
                        tree_state_counter <= tree_state_counter + 1;
                        tree_shift_carry <= (FMA_PIPE + 1) >> (tree_state_counter + 1);
                        for (int i = 0; i < FMA_PIPE + 1; i++) begin
                            accumulator[i] <= addr_output[i];
                        end
                    end
                    if(addr_end_signal0_q) begin
                        if (tree_state_counter == TREE_DEPTH) begin
                            tree_done <= 1;
                        end
                        else begin
                            for (int i = 0; i <  (FMA_PIPE + 1) >> 1; i++) begin
                                if (i < (((FMA_PIPE + 1) >> (tree_state_counter+1)) + tree_shift_carry[0])) begin
                                    adder_input_a[i] <= accumulator[2*i];
                                    if (((FMA_PIPE + 1) >> ((tree_state_counter+1)) + tree_shift_carry[0]) >= 2 * (i)) begin
                                        adder_input_b[i] <= accumulator[2*i + 1];
                                    end else begin
                                        adder_input_b[i] <= 0;
                                    end
                                    addr_start[i] <= 1;
                                end
                            end
                        end
                    end
                    else begin
                        for (int i = 0; i <  (FMA_PIPE + 1); i++) begin
                            addr_start[i] <= 0;
                        end
                    end
                end
                OUT_ACC: begin
                    data_o          <= accumulator[0];
                    data_valid_o    <= 1;
                end
                OUT_FOR: begin
                    if(data_valid_i) begin
                        data_o          <= data_i;
                        data_valid_o    <= data_valid_i;
                    end
                end
                default: begin
                    //does nothing
                end
            endcase
        end
    end
endmodule
