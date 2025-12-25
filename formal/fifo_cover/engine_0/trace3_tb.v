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
  reg [0:0] PI_rst;
  reg [7:0] PI_wdata;
  wire [0:0] PI_clk = clock;
  reg [0:0] PI_wen;
  reg [0:0] PI_ren;
  fifo UUT (
    .rst(PI_rst),
    .wdata(PI_wdata),
    .clk(PI_clk),
    .wen(PI_wen),
    .ren(PI_ren)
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
    // UUT.$auto$async2sync.\cc:107:execute$307  = 1'b0;
    // UUT.$auto$async2sync.\cc:107:execute$343  = 1'b0;
    // UUT.$auto$async2sync.\cc:116:execute$311  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$317  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$329  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$335  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$341  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$347  = 1'b1;
    // UUT.$auto$async2sync.\cc:116:execute$353  = 1'b1;
    // UUT.$auto$async2sync.\cc:234:execute$245  = 5'b00000;
    UUT._witness_.anyinit_procdff_217 = 4'b0000;
    UUT._witness_.anyinit_procdff_219 = 4'b0000;
    // UUT.fifo_reader.$auto$async2sync.\cc:234:execute$243  = 4'b0000;
    // UUT.fifo_writer.$auto$async2sync.\cc:234:execute$243  = 4'b0000;
    UUT.past_nren = 1'b0;
    UUT.past_nwen = 1'b0;
    UUT.data[4'b0000] = 8'b00000000;
    UUT.data[4'b0001] = 8'b00000000;
    UUT.data[4'b0010] = 8'b00000000;

    // state 0
    PI_rst = 1'b0;
    PI_wdata = 8'b00000010;
    PI_wen = 1'b0;
    PI_ren = 1'b1;
  end
  always @(posedge clock) begin
    // state 1
    if (cycle == 0) begin
      PI_rst <= 1'b0;
      PI_wdata <= 8'b00000010;
      PI_wen <= 1'b0;
      PI_ren <= 1'b1;
    end

    // state 2
    if (cycle == 1) begin
      PI_rst <= 1'b0;
      PI_wdata <= 8'b00000000;
      PI_wen <= 1'b0;
      PI_ren <= 1'b0;
    end

    genclock <= cycle < 2;
    cycle <= cycle + 1;
  end
endmodule
