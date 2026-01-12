module fifo_tb;

    // Parameters
    localparam MAX_DATA = 16;

    // Signals
    logic clk;
    logic rst_n;
    logic [7:0] wdata;
    logic [7:0] rdata;
    logic full, empty;

    // Clock generation
    initial clk = 0;
    always #5 clk = ~clk; // 100 MHz clock

    // Instantiate FIFO
    fifo #(.MAX_DATA(MAX_DATA)) dut (
        .clk(clk),
        .rst_n(rst_n),
        .wdata(wdata),
        .rdata(rdata),
        .full(full),
        .empty(empty)
    );

    // Test stimulus
    initial begin
        // Dump waveform
        $dumpfile("scripts/wave.vcd");
        $dumpvars(0, fifo_tb);

        // Initialize
        rst_n = 0;
        wdata = 0;

        // Reset
        #20;
        rst_n = 1;
        wdata = 1;
        // Write some data
        repeat (MAX_DATA*2) begin
            @(negedge clk);
            wdata <= wdata + 1;
        end

        // Let reads happen
        #100;

        $display("Test finished");
        $finish;
    end

    // Optional: monitor signals
    initial begin
        $monitor("time=%0t clk=%b rst_n=%b wdata=%0d rdata=%0d full=%b empty=%b count=%0d wptr=%0d rptr=%0d",
                 $time, clk, rst_n, wdata, rdata, full, empty,
                 dut.count, dut.wptr, dut.rptr);
    end

endmodule
