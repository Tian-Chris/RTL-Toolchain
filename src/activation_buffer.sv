module activation_buffer #(parameter int DATA_WIDTH = 16, parameter int ROW = 4, parameter int COL=4)(
    input  logic                  clk,
    input  logic                  rst_n,
    input  logic [DATA_WIDTH-1:0] data_i              [ROW],
    input  logic                  data_valid_i,
    output logic                  full_o,
    output logic                  empty_o,
    output logic [DATA_WIDTH-1:0] activation_o        [ROW],
    output logic                  activation_enable_o [ROW]
);
    //stores the activation matrix
    logic [DATA_WIDTH-1:0]  act_data [ROW][COL];
    logic [DATA_WIDTH-1:0]  result_data [ROW][COL];
    logic [$clog2(ROW-1):0] act_counter;
    //state reg
    reg full_ff;
    reg empty_ff;

    typedef enum logic [3:0] {
        IDLE    = 4'b0000,
        RLOAD   = 4'b0001,
        WRITE   = 4'b0010,
        RRESULT = 4'b0100,
        WBLOAD  = 4'b1000
    } state_t;
    state_t state, next_state;

    always_comb begin
        full_o = full_ff;
        empty_o = empty_ff;
        case(state)
            IDLE: if(data_valid_i) next_state = RLOAD;
            RLOAD: if(full_ff) next_state = WRITE;
            WRITE: if(!full_ff) next_state = IDLE;
            default: next_state = IDLE;
        endcase
    end

    always_ff @(posedge clk) begin
        if(!rst_n) begin
            state <= IDLE;
            act_counter <= 0;
        end
        else begin
            state <= next_state;

            //takes in data
            case(state)
                IDLE: act_counter <= 0;
                RLOAD: begin
                    empty_ff <= 0;
                    if(act_counter == COL - 2) begin
                        full_ff  <= 1;
                    end
                    if(act_counter == COL - 1) begin
                        act_counter  <= 0;
                    end
                    else begin
                        act_counter <= act_counter + 1;
                    end
                    for(int i = 0; i < ROW; i++) begin
                        act_data[i][act_counter] <= data_i[i];
                    end
                end
                WRITE: begin
                    if(act_counter == COL - 2) begin
                        full_ff <= 0;
                    end
                    for(int i = 0; i < ROW; i++) begin
                        //not fully working second half
                        activation_enable_o[i] <= (act_counter >= i) && (COL+i-act_counter-1 >= 0); //????
                        activation_o[i] <= act_data[i][COL+i-act_counter-1];
                    end
                    act_counter <= act_counter + 1;
                end
                default:;
            endcase

            //loads to systolic array
            if(full_ff && !empty_ff) begin
            end
        end
    end
endmodule
