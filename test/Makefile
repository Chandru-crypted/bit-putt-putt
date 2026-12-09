# Makefile
# See https://docs.cocotb.org/en/stable/quickstart.html for more info

# defaults
SIM ?= icarus
WAVES ?= 1
FST ?= -fst # Use more efficient FST format
TOPLEVEL_LANG ?= verilog
SRC_DIR = $(PWD)/../src
PROJECT_SOURCES = project.v

ifneq ($(GATES),yes)

# RTL simulation:
SIM_BUILD				= sim_build/rtl
VERILOG_SOURCES += $(addprefix $(SRC_DIR)/,$(PROJECT_SOURCES))
VERILOG_SOURCES += $(wildcard $(SRC_DIR)/*.sv)
else

# Gate level simulation:
SIM_BUILD				= sim_build/gl
COMPILE_ARGS    += -DGL_TEST
COMPILE_ARGS    += -DFUNCTIONAL
COMPILE_ARGS    += -DSIM
# Cell models for the PDK in $(PDK) (ihp-sg13cmos5l or ihp-sg13g2), e.g. sg13cmos5l_stdcell.v
PDK ?= ihp-sg13cmos5l
PDK_CELL_PREFIX = $(patsubst ihp-%,%,$(PDK))
PDK_LIBS_REF = $(PDK_ROOT)/$(PDK)/libs.ref
VERILOG_SOURCES += $(PDK_LIBS_REF)/$(PDK_CELL_PREFIX)_io/verilog/$(PDK_CELL_PREFIX)_io.v
# Newer PDK versions ship the UDP (user-defined primitive) models in a separate file
VERILOG_SOURCES += $(wildcard $(PDK_LIBS_REF)/$(PDK_CELL_PREFIX)_stdcell/verilog/$(PDK_CELL_PREFIX)_udp.v)
VERILOG_SOURCES += $(PDK_LIBS_REF)/$(PDK_CELL_PREFIX)_stdcell/verilog/$(PDK_CELL_PREFIX)_stdcell.v

# this gets copied in by the GDS action workflow
VERILOG_SOURCES += $(PWD)/gate_level_netlist.v

endif

# Allow sharing configuration between design and testbench via `include`:
COMPILE_ARGS 		+= -I$(SRC_DIR)

# Include the testbench sources:
VERILOG_SOURCES += $(PWD)/tb.v
TOPLEVEL ?= tb

# List test modules to run, separated by commas and without the .py suffix:
COCOTB_TEST_MODULES ?= test

# Default target when you run `make` alone: run unit tests, then full protocol/project
.PHONY: all unit-counter protocol

all: unit-test protocol

unit-test:
	$(MAKE) sim \
		TOPLEVEL=$(MOD) \
		COCOTB_TEST_MODULES=test_$(MOD) \
		VERILOG_SOURCES="$(SRC_DIR)/$(MOD).sv $(PWD)/iverilog_dump.sv" \
		COMPILE_ARGS="-I$(SRC_DIR) -s iverilog_dump" \
		SIM_BUILD=sim_build/unit_$(MOD)

# # Full project / protocol run (uses your default PROJECT_SOURCES, tb.v, and test.py)
protocol:
	$(MAKE) sim \
		COCOTB_TEST_MODULES=test_protocol_$(NAME) \
		SIM_BUILD=sim_build/protocol_$(NAME)

# include cocotb's make rules to take care of the simulator setup
include $(shell cocotb-config --makefiles)/Makefile.sim

