# Makefile for tiny-regex-c library

C_COMPILER ?= gcc
AR ?= ar
CURL ?= curl -sL -o

# --- Configuration ---
# Installation directories relative to this Makefile's location
INSTALL_LIB_DIR    := ../lib
INSTALL_INCLUDE_DIR := ../include

# --- Project Files ---
SRC_URL_H := https://raw.githubusercontent.com/kokke/tiny-regex-c/master/re.h
SRC_URL_C := https://raw.githubusercontent.com/kokke/tiny-regex-c/master/re.c

HEADER  := re.h
SOURCE  := re.c
OBJECT  := re.o
LIBRARY := libregex.a

.PHONY: all clean install

# Default target: build the library locally
all: $(LIBRARY)

# Install target: move artifacts to the project's public folders
install: $(LIBRARY) $(HEADER)
	@echo "Installing tiny-regex-c artifacts..."
	@mkdir -p $(INSTALL_LIB_DIR)
	@mkdir -p $(INSTALL_INCLUDE_DIR)
	@mv $(LIBRARY) $(INSTALL_LIB_DIR)/
	@mv $(HEADER) $(INSTALL_INCLUDE_DIR)/
	@echo "Installation complete."

$(LIBRARY): $(OBJECT)
	@echo "AR $@"
	@$(AR) rcs $@ $^

$(OBJECT): $(SOURCE) $(HEADER)
	@echo "CC $<"
	@$(C_COMPILER) -c $(SOURCE) -o $(OBJECT)

$(SOURCE):
	@echo "CURL $@"
	@$(CURL) $(SOURCE) $(SRC_URL_C)

$(HEADER):
	@echo "CURL $@"
	@$(CURL) $(HEADER) $(SRC_URL_H)

# Clean removes only local build files
clean:
	@echo "CLEAN tiny-regex-c build artifacts"
	@rm -f $(OBJECT) $(LIBRARY) $(SOURCE) $(HEADER)