module mux #(
    parameter int DATA_WIDTH = 8,
    parameter int NUM_INPUTS = 4
) (
    input  logic                          clk,
    input  logic                          rst_n,
    input  logic                          enable_i,
    input  logic [DATA_WIDTH-1:0]         data0_i,
    input  logic [DATA_WIDTH-1:0]         data1_i,
    input  logic [DATA_WIDTH-1:0]         data2_i,
    input  logic [DATA_WIDTH-1:0]         data3_i,
    input  logic [$clog2(NUM_INPUTS)-1:0] sel_i,
    output logic [DATA_WIDTH-1:0]         data_o,
    output logic                          valid_o
);
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            data_o  <= '0;
            valid_o <= 1'b0;
        end else begin
            if(enable_i) begin
                case(sel_i)
                    2'b00: data_o <= data0_i;
                    2'b01: data_o <= data1_i;
                    2'b10: data_o <= data2_i;
                    2'b11: data_o <= data3_i;
                    default: data_o <= '0;
                endcase
            end
            valid_o <= enable_i;
        end
    end
endmodule
