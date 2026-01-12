`ifndef VERILATOR
module testbench;
  reg [4095:0] vcdfile;
  reg clock;
`else
module testbench(input clock, output reg genclock);
  initial genclock = 1;
`endif
  reg genclock = 1;
  reg [31:0] cycle = 0;
  reg [0:0] PI_rst_n;
  wire [0:0] PI_clk = clock;
  reg [7:0] PI_wdata;
  fifo UUT (
    .rst_n(PI_rst_n),
    .clk(PI_clk),
    .wdata(PI_wdata)
  );
`ifndef VERILATOR
  initial begin
    if ($value$plusargs("vcd=%s", vcdfile)) begin
      $dumpfile(vcdfile);
      $dumpvars(0, testbench);
    end
    #5 clock = 0;
    while (genclock) begin
      #5 clock = 0;
      #5 clock = 1;
    end
  end
`endif
  initial begin
`ifndef VERILATOR
    #1;
`endif
    // UUT.$auto$async2sync.\cc:107:execute$450  = 1'b0;
    // UUT.$auto$async2sync.\cc:116:execute$454  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$460  = 1'b1;
    UUT.\data[0]  = 8'b00000000;
    UUT.\data[10]  = 8'b00000000;
    UUT.\data[11]  = 8'b00000000;
    UUT.\data[12]  = 8'b00000000;
    UUT.\data[13]  = 8'b00000000;
    UUT.\data[14]  = 8'b00000000;
    UUT.\data[15]  = 8'b00000000;
    UUT.\data[1]  = 8'b00000000;
    UUT.\data[2]  = 8'b00000000;
    UUT.\data[3]  = 8'b00000000;
    UUT.\data[4]  = 8'b00000000;
    UUT.\data[5]  = 8'b00000000;
    UUT.\data[6]  = 8'b00000000;
    UUT.\data[7]  = 8'b00000000;
    UUT.\data[8]  = 8'b00000000;
    UUT.\data[9]  = 8'b00000000;
    // UUT.fifo_reader.$auto$async2sync.\cc:234:execute$406  = 4'b0000;
    // UUT.fifo_writer.$auto$async2sync.\cc:234:execute$406  = 4'b0000;

    // state 0
    PI_rst_n = 1'b0;
    PI_wdata = 8'b00000000;
  end
  always @(posedge clock) begin
    // state 1
    if (cycle == 0) begin
      PI_rst_n <= 1'b0;
      PI_wdata <= 8'b00000000;
    end

    genclock <= cycle < 1;
    cycle <= cycle + 1;
  end
endmodule
