.PHONY: all lint sim wave synth show clean help sta formal

TOPS := mux fifo
STA_TIME ?= 1.5 # default clk in ns

ifeq ($(TARGET),)
    ifeq ($(wildcard scripts/.last_target),)
    else
        TARGET := $(shell cat scripts/.last_target)
    endif
endif

SAVE_TARGET := $(shell echo $(TARGET) > scripts/.last_target)

ifeq ($(TARGET),mux)
    TOP := mux
    SRC := src/mux.sv
    SIM := mux_tb
endif

ifeq ($(TARGET),fifo)
    TOP := fifo
    SRC := src/fifo.sv
    SIM := fifo_tb
endif

ifeq ($(TARGET),process_element)
    TOP := process_element
    SRC := src/fmadd.sv src/process_element.sv src/fadd.sv src/pipeline.sv
	FUN := sim/bf16_functions_pkg.sv
    SIM := tb_process_element
endif

ifeq ($(TARGET),fmadd)
    TOP := fmadd
    SRC := src/fmadd.sv
	FUN := sim/bf16_functions_pkg.sv
    SIM := fmadd_tb
endif

ifeq ($(TARGET),fadd)
    TOP := fadd
    SRC := src/fadd.sv
	FUN := sim/bf16_functions_pkg.sv
    SIM := fadd_tb
endif

ifeq ($(TARGET),systolic)
    TOP := systolic
    SRC := src/fmadd.sv src/process_element.sv src/fadd.sv src/pipeline.sv src/systolic.sv
	FUN := sim/bf16_functions_pkg.sv
    SIM := systolic_tb
endif

ifeq ($(TARGET),activation_buffer)
    TOP := activation_buffer
    SRC := src/activation_buffer.sv
	FUN := sim/bf16_functions_pkg.sv
    SIM := activation_buffer_tb
endif

lint:
	@echo "================="
	@echo " TARGET = $(TARGET)"
	@echo "================="

	@echo "================="
	@echo " Verilator lint"
	@echo "================="
	verilator --lint-only -f scripts/verilator.f $(SRC)
	@echo "\n"

	@echo "================="
	@echo " Verible lint"
	@echo "================="
	verible-verilog-lint --rules_config=scripts/.rules.verible_lint $(SRC)
	@echo "\n"

lint-all:
	@echo "================="
	@echo " TARGET = $(TARGET)"
	@echo "================="

	@echo "================="
	@echo " Verilator lint"
	@echo "================="
	verilator --lint-only -f scripts/verilator.f sim/$(SIM).sv $(SRC)
	@echo "\n"

	@echo "================="
	@echo " Verible lint"
	@echo "================="
	verible-verilog-lint --rules_config=scripts/.rules.verible_lint $(SRC) sim/$(SIM).sv
	@echo "\n"

help:
	@echo "================="
	@echo " help"
	@echo "================="
	@echo "Usage: make [target] [VAR=value]"
	@echo ""
	@echo "Targets:"
	@echo "  help         - help message"
	@echo "  lint         - run Verilator and Verible lint on SRC"
	@echo "  lint-all     - lints SRC and SIM"
	@echo "  sim          - compile and run simulation with Verilator"
	@echo "  wave         - open waveform in GTKWave"
	@echo "  synth        - synthesize design with Yosys using Nangate library"
	@echo "  show         - synthesize and show design"
	@echo "  sta          - run OpenSTA timing analysis use arg STA_TIME=value for clk period"
	@echo "  formal       - runs SymbiYosys"
	@echo "  clean        - cleans obj_dir"
	@echo "  all          - run lint -> sim -> synth -> sta"
	@echo ""
	@echo "Variables:"
	@echo "  TARGET       - which system to target"
	@echo "  STA_TIME     - clk period for sta"
	@echo "\n"

sim:
	@echo "================="
	@echo " Simulation"
	@echo "================="
	verilator --binary -f scripts/verilator.f \
		sim/$(SIM).sv $(SRC) $(FUN) \
		--top-module $(SIM)
	./obj_dir/V$(SIM)
	@echo "\n"

wave:
	@echo "================="
	@echo " Wave"
	@echo "================="
	gtkwave scripts/wave.vcd
	@echo "\n"

synth:
	@echo "================="
	@echo " Synthesis"
	@echo "================="
	yosys -p "\
	read_liberty -lib scripts/NangateOpenCellLibrary_typical.lib; \
	read_verilog -sv $(SRC); \
	synth -top $(TOP); \
	dfflibmap -liberty scripts/NangateOpenCellLibrary_typical.lib; \
	abc -liberty scripts/NangateOpenCellLibrary_typical.lib; \
	stat; \
	write_verilog scripts/mapped.v"
	@echo "\n"

show:
	@echo "================="
	@echo " Show"
	@echo "================="
	yosys -p "\
	read_liberty -lib scripts/NangateOpenCellLibrary_typical.lib; \
	read_verilog -sv $(SRC); \
	hierarchy -top $(TOP); \
	flatten; \
	proc; \
	opt; \
	show;"
	@echo "\n"

show-2:
	@echo "================="
	@echo " Show"
	@echo "================="
	yosys -p "\
	read_liberty -lib scripts/NangateOpenCellLibrary_typical.lib; \
	read_verilog -sv $(SRC); \
	synth -top $(TOP); \
	dfflibmap -liberty scripts/NangateOpenCellLibrary_typical.lib; \
	abc -liberty scripts/NangateOpenCellLibrary_typical.lib; \
	hierarchy -top $(TOP); \
	flatten; \
	proc; \
	opt; \
	show; \
	stat; \
	write_verilog scripts/mapped.v"
	@echo "\n"

clean:
	@echo "================="
	@echo " Clean"
	@echo "================="
	rm -rf obj_dir *.vcd
	@echo "\n"

sta:
	@echo "================="
	@echo " STA"
	@echo "================="
	@{ \
		echo "read_liberty scripts/NangateOpenCellLibrary_typical.lib"; \
		echo "read_verilog scripts/mapped.v"; \
		echo "link_design $(TOP)"; \
		echo "create_clock -name clk -period $(STA_TIME) {clk}"; \
		echo "set_input_delay -clock clk 1 [all_inputs]"; \
		echo "report_checks -path_delay min_max"; \
	} | sta
	@echo "\n"

formal:
	@echo "================="
	@echo " STA"
	@echo "================="
	sby -f ./formal/$(TOP).sby  
	@echo "\n"

all: sim synth sta