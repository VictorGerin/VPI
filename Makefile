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

# --- Simulation Environment ---
# Select the simulation environment: icarus (default) or questa
SIM ?= icarus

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
C_COMPILER   := gcc
ifeq ($(SIM),icarus)
COMPILER     := iverilog
SIMULATOR    := vvp
WAVE_VIEWER  := gtkwave
ICARUS_PATH  := C:/iverilog
else ifeq ($(SIM),questa)
QUESTA_PATH  ?= C:/intelFPGA_lite/24.1std/questa_fse
VLIB         := $(QUESTA_PATH)/win64/vlib
VLOG         := $(QUESTA_PATH)/win64/vlog
VSIM         := $(QUESTA_PATH)/win64/vsim
WAVE_VIEWER  := $(VSIM) -gui
endif

# --- Recursive Wildcard Function ---
# Usage: $(call rwildcard, <path>, <pattern>)
rwildcard = $(wildcard $1$2) $(foreach d,$(wildcard $1*),$(call rwildcard,$d/,$2))

# --- Source Files ---
RTL_SOURCES   := $(call rwildcard,$(RTL_DIR)/,*.v) $(call rwildcard,$(RTL_DIR)/,*.sv)
VERILOG_INCLUDE_PATHS := 
VERILOG_FLAGS := 

VPI_SHARED_SOURCES := $(wildcard $(VPI_LIB_SOURCE_DIR)/*.c)
VPI_MAIN_SOURCES   := $(wildcard $(VPI_SRC_DIR)/*.c)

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

VPI_ALL_SOURCES    := $(VPI_MAIN_SOURCES) $(VPI_SHARED_SOURCES)

# --- VPI and Simulation Target Definitions (PARAMETRIZED) ---
VPI_MODULE_BASENAME := $(BUILD_DIR)/$(TB_BASE_NAME)_vpi

ifeq ($(SIM),icarus)
  # --- Icarus Verilog Config ---
  VPI_MODULE_FILE   := $(VPI_MODULE_BASENAME).vpi
  VPI_FLAGS         := -m$(VPI_MODULE_FILE)
  VPI_INCLUDE_FLAGS := -I$(ICARUS_PATH)/include/iverilog
  VPI_LIB_FLAGS     := -L$(ICARUS_PATH)/lib -lvpi
else ifeq ($(SIM),questa)
  # --- QuestaSim Config ---
  VPI_MODULE_FILE   := $(VPI_MODULE_BASENAME).dll
  VPI_FLAGS         := -pli $(CURDIR)/$(VPI_MODULE_FILE)
  VPI_INCLUDE_FLAGS := -I$(QUESTA_PATH)/include
  VPI_LIB_FLAGS     := -L"$(QUESTA_PATH)/win64" -lmtipli -Wl,--export-all-symbols
endif

# --- Definição dos Alvos de Compilação (PARAMETRIZADO) ---
VVP_FILE      := $(BUILD_DIR)/$(TB_BASE_NAME).vvp
WAVE_FILE     := $(BUILD_DIR)/wave_$(TEST_NAME).vcd
QUESTA_WAVE_FILE := $(BUILD_DIR)/wave_$(TEST_NAME).wlf
QUESTA_WORK_DIR  := $(BUILD_DIR)/work

ifeq ($(SIM),icarus)
  COMPILE_TARGET := $(VVP_FILE)
else ifeq ($(SIM),questa)
  # O alvo para Questa é um arquivo de controle (sentinel file)
  COMPILE_TARGET := $(BUILD_DIR)/.questa_compiled
endif


# --- Alvos Principais (Main Targets) ---
.PHONY: run compile view wave vpi
.DEFAULT_GOAL := run

vpi: $(VPI_MODULE_FILE)
	@echo "VPI module built successfully: $(VPI_MODULE_FILE)"

run: $(COMPILE_TARGET)
ifeq ($(SIM),icarus)
	@echo "--- Running simulation for $(TEST) with Icarus Verilog..."
	@$(SIMULATOR) -M$(BUILD_DIR) $< +WAVEFORM=$(WAVE_FILE)
else ifeq ($(SIM),questa)
	@echo "--- Running simulation for $(TEST) with QuestaSim..."
	$(VSIM) -c -work $(QUESTA_WORK_DIR) -do "transcript file $(BUILD_DIR)/transcript.log; run -all; quit" $(TB_BASE_NAME) $(VPI_FLAGS); rm -f transcript
endif

compile: $(COMPILE_TARGET)
	@echo "Compilation successful for $(TEST) with $(SIM)."

view: $(COMPILE_TARGET)
ifeq ($(SIM),icarus)
	@$(MAKE) run
	@$(MAKE) wave
else ifeq ($(SIM),questa)
	@echo "--- Opening simulation in GUI mode for $(TEST) with QuestaSim..."
	$(VSIM) -gui -work $(QUESTA_WORK_DIR) -do "transcript file $(BUILD_DIR)/transcript_gui.log; add wave -r /*; run 1ms" $(TB_BASE_NAME) $(VPI_FLAGS); rm -f transcript
endif

wave:
ifeq ($(SIM),icarus)
	@echo "Opening waveform: $(WAVE_FILE)"
	@$(WAVE_VIEWER) $(WAVE_FILE)
else ifeq ($(SIM),questa)
	@echo "--- Opening waveform in QuestaSim GUI..."
	@$(WAVE_VIEWER) -view $(QUESTA_WAVE_FILE)
endif


# --- Regras de Compilação do Verilog (Build Rules) ---

# Regra para Icarus
ifeq ($(SIM),icarus)
$(COMPILE_TARGET): $(VPI_MODULE_FILE) $(SIM_TB_DIR)/$(TB_FILE) $(RTL_SOURCES)
	@echo "--- Compiling Verilog for testbench: $(TEST) (Icarus)..."
	@$(COMPILER) -o $@ $(VERILOG_FLAGS) $(VPI_FLAGS) $(VERILOG_INCLUDE_PATHS) $(SIM_TB_DIR)/$(TB_FILE) $(RTL_SOURCES)
endif

# Regra para Questa
ifeq ($(SIM),questa)
$(COMPILE_TARGET): $(VPI_MODULE_FILE) $(SIM_TB_DIR)/$(TB_FILE) $(RTL_SOURCES)
	@echo "--- Cleaning and preparing QuestaSim work library..."
	@rm -rf $(QUESTA_WORK_DIR)
	@mkdir -p $(BUILD_DIR)
	@echo "--- Compiling Verilog for testbench: $(TEST) (Questa)..."
	@$(VLIB) $(QUESTA_WORK_DIR)
	@$(VLOG) -work $(QUESTA_WORK_DIR) $(VERILOG_FLAGS) $(VERILOG_INCLUDE_PATHS) \
		+define+WAVEFORM_FILE="\"$(QUESTA_WAVE_FILE)\"" \
		$(SIM_TB_DIR)/$(TB_FILE) $(RTL_SOURCES)
	@touch $@
endif

# --- Unified VPI Build Rule ---
$(VPI_MODULE_FILE): $(VPI_ALL_SOURCES)
	@echo "Building single VPI module for $(SIM): $@"
	@mkdir -p $(BUILD_DIR)
	$(C_COMPILER) -m64 $(VPI_DEBUG_FLAGS) -shared -o $@ $(VPI_ALL_SOURCES) \
		-I$(VPI_LIB_HEADER_DIR) $(LIBEXT_INCLUDE_FLAG) \
		$(VPI_INCLUDE_FLAGS) \
		$(LIBEXT_FLAGS) $(VPI_LIB_FLAGS)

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