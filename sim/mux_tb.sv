/* verilator lint_off DECLFILENAME */
/* verilator lint_off UNUSEDSIGNAL */
/* verilator lint_off UNDRIVEN */

parameter int DataWidth = 8;
parameter int NumInputs = 4;

class MyTest;
    rand bit [DataWidth-1:0]         test [NumInputs];
    rand bit [$clog2(NumInputs)-1:0] sel;
endclass

task automatic rand_check (
    input  MyTest                        test,
    output logic                         enable,
    output logic [DataWidth-1:0]         data   [NumInputs],
    output logic [$clog2(NumInputs)-1:0] select,
    input  logic [DataWidth-1:0]         data_o
);
    if (test.randomize() == 0) begin
        $fatal("Randomization failed");
    end
    data   = test.test;
    select = test.sel;
    enable = 1;
endtask //automatic

module mux_tb;
    logic clk;
    logic rst_n;

    logic [DataWidth-1:0] data   [NumInputs];
    logic [$clog2(NumInputs)-1:0] select;

    logic [DataWidth-1:0] data_o;
    logic enable;
    logic valid;

    MyTest test;

    mux #(
        .DATA_WIDTH(DataWidth),
        .NUM_INPUTS(NumInputs)
    ) myMux (
        .clk     (clk),
        .rst_n   (rst_n),
        .enable_i(enable),

        .data0_i (data[0]),
        .data1_i (data[1]),
        .data2_i (data[2]),
        .data3_i (data[3]),

        .sel_i   (select),
        .data_o  (data_o),
        .valid_o (valid)
    );

    reg [3:0] testv, testv2;
    initial begin
        $dumpfile("scripts/wave.vcd");
        $dumpvars(0, mux_tb);
        testv = 4'b1001;
        $display(testv);
        testv2 = testv >> -2;
        $display(testv2);

        clk   = 0;
        enable = 0;
        rst_n = 1;

        test = new();
        #20;
        #100;

        rst_n = 0;
        $display("[PASSED]");
        $finish;
    end

    always #5 clk = ~clk;

    logic [DataWidth-1:0] expected;

    always_ff @(negedge clk or negedge rst_n) begin
        if (valid) begin
            assert(data_o == expected) else $fatal("[FAILED]");
        end
        if (!rst_n) begin
            enable <= 0;
            expected <= 0;
        end else begin
            rand_check(test, enable, data, select, data_o);
            expected <= test.test[test.sel];
        end
    end
endmodule
