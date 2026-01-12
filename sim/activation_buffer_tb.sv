module activation_buffer_tb;
    localparam int ROW = 4;
    localparam int COL = 4;
    localparam int DATA_WIDTH = 16;
    logic                  clk;
    logic                  rst_n;
    logic [DATA_WIDTH-1:0] data_o      [ROW];
    logic                  data_valid;

    activation_buffer #(.DATA_WIDTH(DATA_WIDTH), .ROW(ROW), .COL(COL)) buffer (
        .clk(clk),
        .rst_n(rst_n),
        .data_i(data_o),
        .data_valid_i(data_valid)
    );
    initial clk = 0;
    always #5 clk = ~clk;

    initial begin
        $dumpfile("scripts/wave.vcd");
        $dumpvars(0, activation_buffer_tb);
        rst_n = 1;
        @(negedge clk);
        for (int j = 0; j < COL; j++) begin
            @(negedge clk);
            //THIS HAS TO COME 1 CYCLE BEFORE OR I HAVE TO FIX IT
            data_valid = 1;
            @(negedge clk);
            for (int i = 0; i < ROW; i++) begin
                data_o[i] <= i + j;
            end
        end
        #50;
        $finish;
    end
endmodule