module systolic #(parameter DATA_WIDTH = 16, parameter ROWS = 4, parameter COLS = 4) (
    input  logic clk,
    input  logic rst_n,
    input  logic stop_weight_i,
    input  logic clear_all_i,
    
    input  logic [DATA_WIDTH-1:0] activation_i      [0:ROWS-1],
    input  logic                  activation_enable_i [0:ROWS-1],
    input  logic                  end_signal_i      [0:ROWS-1],
    
    input  logic [DATA_WIDTH-1:0] weight_i          [0:COLS-1],
    input  logic                  weight_enable_i   [0:COLS-1],
    
    output logic [DATA_WIDTH-1:0] data_o            [0:ROWS-1],
    output logic                  data_valid_o      [0:ROWS-1]
);
    
    logic [DATA_WIDTH-1:0] act_w            [0:ROWS-1][0:COLS];  
    logic                  act_enable_w     [0:ROWS-1][0:COLS];
    logic                  end_signal_w     [0:ROWS-1][0:COLS];
    
    logic [DATA_WIDTH-1:0] weight_w         [0:ROWS][0:COLS-1];
    logic                  weight_enable_w  [0:ROWS][0:COLS-1];
    
    logic [DATA_WIDTH-1:0] data_w           [0:ROWS-1][0:COLS];
    logic                  data_valid_w     [0:ROWS-1][0:COLS];
    
    genvar r, c;
    generate
        for (r = 0; r < ROWS; r = r+1) begin
            assign act_w[r][0] = activation_i[r];
            assign act_enable_w[r][0] = activation_enable_i[r];
            assign end_signal_w[r][0] = end_signal_i[r];
            assign data_valid_w[r][COLS] = 0;
        end
        for (c = 0; c < COLS; c = c+1) begin
            assign weight_w[0][c] = weight_i[c];
            assign weight_enable_w[0][c] = weight_enable_i[c];
        end
    endgenerate
    
    generate
        for (r = 0; r < ROWS; r = r+1) begin
            for (c = 0; c < COLS; c = c+1) begin
                process_element #(.DATA_WIDTH(DATA_WIDTH)) pe (
                    .clk(clk),
                    .rst_n(rst_n),
                    .stop_weight_i(stop_weight_i),
                    .clear_all_i(clear_all_i),
    
                    .weight_i(weight_w[r][c]),
                    .weight_enable_i(weight_enable_w[r][c]),
                    .weight_o(weight_w[r+1][c]),
                    .weight_enable_o(weight_enable_w[r+1][c]),
    
                    .activation_i(act_w[r][c]),
                    .activation_enable_i(act_enable_w[r][c]),
                    .end_signal_i(end_signal_w[r][c]),
                    .activation_o(act_w[r][c+1]),
                    .activation_enable_o(act_enable_w[r][c+1]),
                    .end_signal_o(end_signal_w[r][c+1]),
    
                    //outputs
                    .data_i(data_w[r][c+1]),
                    .data_valid_i(data_valid_w[r][c+1]),
                    .data_o(data_w[r][c]),
                    .data_valid_o(data_valid_w[r][c])
                );
            end
        end
    endgenerate
    
    generate
        for (r = 0; r < ROWS; r = r+1) begin
            assign data_o[r] = data_w[r][0]; 
            assign data_valid_o[r] = data_valid_w[r][0];
        end
    endgenerate
endmodule
