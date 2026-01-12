# STA script for OpenSTA
read_liberty scripts/NangateOpenCellLibrary_typical.lib
read_verilog mapped.v
link_design mux

# Create a 10 ns clock on input 'clk'
create_clock -name clk -period 1.2 {clk}
set_input_delay -clock clk 1 {data0_i data1_i data2_i data3_i sel_i enable_i rst_n}

# Run setup/hold timing reports
report_checks -path_delay min_max