# Makefile for RISC-V Verilog Project

# Goals that trigger the recursive build
RECURSIVE_GOALS := run compile view all

# This is the interception logic for the top-level make call.
ifeq ($(MAKELEVEL), 0)
  # Check if the user's goal is one of the ones we need to intercept.
  ifneq ($(filter $(RECURSIVE_GOALS),$(MAKECMDGOALS)),)
    # Define a simple recipe for the user's goal which builds deps and then re-invokes.
    .PHONY: $(MAKECMDGOALS)
    $(MAKECMDGOALS):
	@echo "--- Top-Level Make: Building dependencies for goal '$(MAKECMDGOALS)'... ---"
	@$(MAKE) build-deps
	@echo "--- Top-Level Make: Re-invoking for goal '$(MAKECMDGOALS)'... ---"
	@$(MAKE) $(MAKECMDGOALS)

    # This is the key: stop processing the rest of the Makefile for the top-level call.
    # This avoids the "overriding recipe" warning.
    override_and_stop := 1
  endif
endif

# The rest of this Makefile is only parsed if we are in the recursive call,
# or if the user specified a non-recursive goal (like 'clean' or 'help').
ifneq ($(override_and_stop), 1)

# --- Directories ---
RTL_DIR      := rtl
SIM_TB_DIR   := sim/testbenches
BUILD_DIR    := build
VPI_SRC_DIR  := src/vpi
VPI_LIB_HEADER_DIR := src/lib/include
VPI_LIB_SOURCE_DIR := src/lib/source

# --- External Libraries (Automatic Detection) ---
LIBEXT_ROOT_DIR      := libs
LIBEXT_INCLUDE_DIR   := $(LIBEXT_ROOT_DIR)/include
LIBEXT_LIB_DIR       := $(LIBEXT_ROOT_DIR)/lib

# --- Compiler Flags for External Libs ---
LIBEXT_INCLUDE_FLAG := -I$(LIBEXT_INCLUDE_DIR)

# This wildcard will now work because it is evaluated in the second, recursive run.
STATIC_LIBS := $(wildcard $(LIBEXT_LIB_DIR)/*.a)
SHARED_LIBS := $(wildcard $(LIBEXT_LIB_DIR)/*.so) $(wildcard $(LIBEXT_LIB_DIR)/*.dll)

SHARED_LIB_NAMES := $(patsubst lib%,%,$(basename $(notdir $(SHARED_LIBS))))
SHARED_LIB_FLAGS := $(patsubst %,-l%,$(SHARED_LIB_NAMES))

LIBEXT_FLAGS := $(STATIC_LIBS) -L$(LIBEXT_LIB_DIR) $(SHARED_LIB_FLAGS)

# --- Managed Dependencies ---
.PHONY: build-deps
TINY_REGEX_DIR := libs/tiny-regex-c
MANAGED_REGEX_LIB_DEST := $(LIBEXT_LIB_DIR)/libregex.a

# This target builds all managed dependencies.
build-deps: $(MANAGED_REGEX_LIB_DEST)

# Rule to build and install tiny-regex-c by calling its own install target.
$(MANAGED_REGEX_LIB_DEST):
	@echo "--- Building and installing managed dependency: tiny-regex-c ---"
	@$(MAKE) -C $(TINY_REGEX_DIR) install
	@$(MAKE) -C $(TINY_REGEX_DIR) clean

# --- Tools ---
COMPILER     := iverilog
SIMULATOR    := vvp
WAVE_VIEWER  := gtkwave
C_COMPILER   := gcc

# --- Icarus Verilog Installation Path ---
ICARUS_PATH  := C:/iverilog

# --- Recursive Wildcard Function ---
# Usage: $(call rwildcard, <path>, <pattern>)
rwildcard = $(wildcard $1$2) $(foreach d,$(wildcard $1*),$(call rwildcard,$d/,$2))

# --- Source Files ---
RTL_SOURCES   := $(call rwildcard,$(RTL_DIR)/,*.v) $(call rwildcard,$(RTL_DIR)/,*.sv)
VERILOG_INCLUDE_PATHS := -I$(RTL_DIR)/RISC_V/sva
VERILOG_FLAGS := -g2009 -gassertions

VPI_SHARED_SOURCES := $(wildcard $(VPI_LIB_SOURCE_DIR)/*.c)
VPI_MAIN_SOURCES   := $(wildcard $(VPI_SRC_DIR)/*.c)

# --- Generated VPI Modules and Flags ---
VPI_MODULES   := $(patsubst $(VPI_SRC_DIR)/%.c, $(BUILD_DIR)/%.vpi, $(VPI_MAIN_SOURCES))
VPI_FLAGS     := $(patsubst %, -m %, $(VPI_MODULES))

# --- Simulation Variables ---
ifeq ($(TEST),)
  TEST := vpi_example
endif

# Strip .v or .sv extension from TEST variable
TEST_NAME := $(patsubst %.v,%,$(patsubst %.sv,%,$(TEST)))
# Get the extension
TEST_EXT := $(suffix $(TEST))

# if TEST_NAME starts with "tb_" then use it as is, otherwise prepend "tb_"
ifeq ($(filter tb_%,$(TEST_NAME)),)
  TB_BASE_NAME := tb_$(TEST_NAME)
else
  TB_BASE_NAME := $(TEST_NAME)
endif

# Determine the file to use
ifeq ($(TEST_EXT),)
  # No extension provided, find the file
  TB_FILE_PATH := $(firstword $(wildcard $(SIM_TB_DIR)/$(TB_BASE_NAME).v $(SIM_TB_DIR)/$(TB_BASE_NAME).sv))
  ifeq ($(TB_FILE_PATH),)
    # Default to .v for a clear error message if not found
    TB_FILE := $(TB_BASE_NAME).v
  else
    TB_FILE := $(notdir $(TB_FILE_PATH))
  endif
else
  # Extension provided
  TB_FILE := $(TB_BASE_NAME)$(TEST_EXT)
endif

VVP_FILE := $(BUILD_DIR)/$(TB_BASE_NAME).vvp
WAVE_FILE := $(BUILD_DIR)/wave_$(TEST_NAME).vcd

# --- Main Targets (for recursive make) ---
.PHONY: run compile view wave
.DEFAULT_GOAL := run

run: $(VVP_FILE)
	@echo "--- Running simulation for $(TEST)..."
	@$(SIMULATOR) -M$(BUILD_DIR) $< +WAVEFORM=$(WAVE_FILE)

compile: $(VVP_FILE)
	@echo "Compilation of Verilog successful for $(TEST)."

view: run wave

wave:
	@echo "Opening waveform: $(WAVE_FILE)"
	$(WAVE_VIEWER) $(WAVE_FILE)

# --- VPI Debug Flags ---
VPI_DEBUG_FLAGS := -g

# --- Build Rules ---
$(VVP_FILE): $(VPI_MODULES) $(SIM_TB_DIR)/$(TB_FILE) $(RTL_SOURCES)
	@echo "--- Compiling Verilog for testbench: $(TEST)..."
	@$(COMPILER) -o $@ $(VERILOG_FLAGS) $(VPI_FLAGS) $(VERILOG_INCLUDE_PATHS) $(SIM_TB_DIR)/$(TB_FILE) $(RTL_SOURCES)

$(BUILD_DIR)/%.vpi: $(VPI_SRC_DIR)/%.c $(VPI_SHARED_SOURCES)
	@echo "Building VPI module for '$*' with debug flags: $(VPI_DEBUG_FLAGS)..."
	@mkdir -p $(BUILD_DIR)
	$(C_COMPILER) $(VPI_DEBUG_FLAGS) -shared -o $@ $< $(VPI_SHARED_SOURCES) -I$(VPI_LIB_HEADER_DIR) $(LIBEXT_INCLUDE_FLAG) -I$(ICARUS_PATH)/include/iverilog -L$(ICARUS_PATH)/lib $(LIBEXT_FLAGS) -lvpi

# --- Housekeeping ---
.PHONY: all clean help

all: 
	@$(MAKE) -C . $(patsubst %, all-recursive-goal-%, $(patsubst $(SIM_TB_DIR)/tb_%.v,%,$(wildcard $(SIM_TB_DIR)/tb_*.v)))

.PHONY: $(patsubst %, all-recursive-goal-%, $(patsubst $(SIM_TB_DIR)/tb_%.v,%,$(wildcard $(SIM_TB_DIR)/tb_*.v)))
$(patsubst %, all-recursive-goal-%, $(patsubst $(SIM_TB_DIR)/tb_%.v,%,$(wildcard $(SIM_TB_DIR)/tb_*.v))):
	@echo "==================== Running test: $(patsubst all-recursive-goal-%,%,$@) ===================="
	@$(MAKE) run TEST=$(patsubst all-recursive-goal-%,%,$@)

clean:
	@echo "Cleaning build directory..."
	rm -rf $(BUILD_DIR)/*
	@echo "Cleaning installed libraries..."
	rm -f $(LIBEXT_LIB_DIR)/*
	rm -f $(LIBEXT_INCLUDE_DIR)/*

help:
	@echo "RISC-V Processor Makefile"
	@echo "Usage: make [target] [TEST=<test_name>]"
	@echo "Main Targets: run, compile, view, all, clean"

endif # End of the main override block