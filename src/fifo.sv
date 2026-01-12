module addr_gen
#(  parameter int MAX_DATA=16
) ( input en, clk, rst_n,
    output reg [3:0] addr
);
    initial addr <= 0;

    always @(posedge clk or negedge rst_n)
        if (!rst_n)
            addr <= 0;
        else if (en) begin
            if (addr == MAX_DATA-1)
                addr <= 0;
            else
                addr <= addr + 1;
        end
endmodule

module fifo #(parameter byte MAX_DATA = 16) (
    input  logic       clk, rst_n,
    input  logic [7:0] wdata,
    output logic [7:0] rdata,
    output logic       full, empty
);
    reg [7:0] data [MAX_DATA];
    reg [4:0] count;
    reg [3:0] wptr;
    reg [3:0] rptr;
    wire ren, wen;

    assign count = (wptr - rptr + MAX_DATA) % MAX_DATA;
    assign empty = (count == 0);
    assign full  = (count == MAX_DATA);
    assign rdata = data[rptr];
    assign wen = (!full);
    assign ren = (!empty);

    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
        end
        else if(wen) begin
            data[wptr] <= wdata;
        end
    end
    // addr_gen for both write and read addresses
    addr_gen #(.MAX_DATA(MAX_DATA))
    fifo_writer (
        .en     (wen),
        .clk    (clk),
        .rst_n  (rst_n),
        .addr   (wptr)
    );

    addr_gen #(.MAX_DATA(MAX_DATA))
    fifo_reader (
        .en     (ren),
        .clk    (clk),
        .rst_n  (rst_n),
        .addr   (rptr)
    );

    always @(posedge clk) begin
        rst_h: cover (rst_n);
        rst_l: cover (!rst_n);
        rst:           assert(rst_n || (!rst_n && count == 0 && wptr == 0 && rptr == 0 && !full && empty));
        overflow_data: assert(count <= MAX_DATA);
        overflow_ptr:  assert(wptr <= MAX_DATA-1 && rptr <= MAX_DATA-1);
        impos_state:   assert(!(empty && full));
        count_check: assert(count == (wptr - rptr + MAX_DATA) % MAX_DATA);
        full_check: assert(full == (count == MAX_DATA));
        empty_check: assert(empty == (count == 0));
    end
endmodule
