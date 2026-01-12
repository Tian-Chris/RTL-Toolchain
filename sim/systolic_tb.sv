`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/01/2025 05:01:32 PM
// Design Name: 
// Module Name: systolic_tb
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module systolic_tb;
    parameter DATA_WIDTH = 16;
    parameter ROWS       = 16;
    parameter COLS       = 16;
    // 2by2 = 4080
    // 1by1 = 4000
    // 4by4 = 4100
    //... 16 by 16 = 4100 + 80 * 6 = 4400
    // 5by5 = 4120??
    // 6by6 = 4160??
    // 8by8 = 4190??

    logic clk;
    logic rst_n;
    
    logic STOP_WEIGHT_i;
    logic CLEAR_ALL_i;
    
    logic [DATA_WIDTH-1:0] activation_in [0:ROWS-1];
    logic                  ACTIVATION_ENABLE_in [0:ROWS-1];
    logic                  END_SIGNAL_in [0:ROWS-1];
    
    logic [DATA_WIDTH-1:0] weight_in [0:COLS-1];
    logic                  WEIGHT_ENABLE_in [0:COLS-1];
    logic [DATA_WIDTH-1:0] data_i [0:ROWS-1];
    logic                  data_valid_i [0:ROWS-1];

    logic [DATA_WIDTH-1:0] matrix_1 [0:ROWS-1][0:COLS-1];
    logic [DATA_WIDTH-1:0] matrix_2 [0:ROWS-1][0:COLS-1];
    logic [DATA_WIDTH-1:0] matrix_output [0:ROWS-1][0:COLS-1];

    systolic #(
        .DATA_WIDTH(DATA_WIDTH),
        .ROWS(ROWS),
        .COLS(COLS)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .stop_weight_i(STOP_WEIGHT_i),
        .clear_all_i(CLEAR_ALL_i),
        .activation_i(activation_in),
        .activation_enable_i(ACTIVATION_ENABLE_in),
        .end_signal_i(END_SIGNAL_in),
        .weight_i(weight_in),
        .weight_enable_i(WEIGHT_ENABLE_in),
        .data_o(data_i),
        .data_valid_o(data_valid_i)
    );
    int MAXLEN = (ROWS > COLS) ? ROWS : COLS;
    int w_start;
    int w_end;
    int a_start;
    int a_end;
    initial clk = 0;
    always #5 clk = ~clk; 
    
    initial begin
        $dumpfile("scripts/wave.vcd");
        $dumpvars(0, systolic_tb);
        rst_n = 0;
        STOP_WEIGHT_i = 0;
        CLEAR_ALL_i = 0;

        for (int i=0; i<ROWS; i++) begin
            activation_in[i] = 0;
            ACTIVATION_ENABLE_in[i] = 0;
            END_SIGNAL_in[i] = 0;
            for (int j=0; j<COLS; j++) begin
                matrix_1[i][j] = 16'h3F80;
                matrix_2[i][j] = 16'h4000;
            end
        end

        for (int j=0; j<COLS; j++) begin
            weight_in[j] = 0;
            WEIGHT_ENABLE_in[j] = 0;
        end
    
        #20;
        rst_n = 1;

        #10;
        weight_in[0] = matrix_1[0][0];
        WEIGHT_ENABLE_in[0] = 1;
    
        activation_in[0] = matrix_2[0][0];
        ACTIVATION_ENABLE_in[0] = 1;
        
        for (int t = 0; t < 2*MAXLEN - 1; t++) begin
            
            // Clear all enables
            for (int r = 0; r < ROWS; r++) ACTIVATION_ENABLE_in[r] = 0;
            for (int c = 0; c < COLS; c++) WEIGHT_ENABLE_in[c] = 0;

            //-----------------------------------------
            // WEIGHT triangular window
            //-----------------------------------------
            w_start = (t < COLS) ? 0          : (t - COLS + 1);
            w_end   = (t < COLS) ? t          : (COLS - 1);

            for (int c = w_start; c <= w_end; c++) begin
                WEIGHT_ENABLE_in[c] = 1;
                weight_in[c]        = matrix_2[0][c];   // or your B matrix
            end

            //-----------------------------------------
            // ACTIVATION triangular window
            //-----------------------------------------
            a_start = (t < ROWS) ? 0          : (t - ROWS + 1);
            a_end   = (t < ROWS) ? t          : (ROWS - 1);

            for (int r = a_start; r <= a_end; r++) begin
                ACTIVATION_ENABLE_in[r] = 1;
                activation_in[r]        = matrix_1[r][0];  // or your A matrix
            end
            #10;  // one clock cycle
        end

        for (int i=0; i<ROWS; i++) begin
            activation_in[i] = 0;
            ACTIVATION_ENABLE_in[i] = 0;
            END_SIGNAL_in[i] = 1;
        end

        for (int j=0; j<COLS; j++) begin
            weight_in[j] = 0;
            WEIGHT_ENABLE_in[j] = 0;
        end
    end
    
    int r[ROWS] = '{default: 0};
    always @(posedge clk) begin
        for (int i=0; i < ROWS; i++) begin
            if (data_valid_i[i]) begin
                matrix_output[i][r[i]] <= data_i[i];
                r[i] <= r[i] + 1;
            end
        end
        if (matrix_full()) begin
            print_matrix();
            $finish;
        end
    end
    function automatic bit matrix_full();
        matrix_full = 1;
        foreach (r[i]) begin
            if (r[i] < COLS)
                matrix_full = 0;
        end
    endfunction

    task automatic print_matrix();
    $display("------ MATRIX OUTPUT ------");
    for (int i = 0; i < ROWS; i++) begin
        $write("Row %0d : ", i);
        for (int j = 0; j < COLS; j++) begin
            $write("%h ", matrix_output[i][j]);
        end
        $write("\n");
    end
    endtask

endmodule

