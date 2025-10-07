# Verilog Project with VPI

This project is a Verilog project that uses VPI (Verilog Programming Interface) to interact with the Verilog simulation from C code.

## Project Structure

```
.
├── build/                # Build artifacts
├── libs/                 # External libraries
├── rtl/                  # Verilog source files
├── sim/
│   ├── testbenches/      # Testbench files
│   └── vectors/          # Test vectors
├── src/
│   ├── lib/              # C library source code
│   └── vpi/              # VPI source code
├── .gitignore
├── Makefile
└── README.md
```

## Prerequisites

This project is tested on Windows with Icarus Verilog. To build the VPI modules, you will need to have MSYS2 MINGW64 and `gcc` installed.

- [Icarus Verilog](http://iverilog.icarus.com/)
- [GTKWave](http://gtkwave.sourceforge.net/)
- [MSYS2](https://www.msys2.org/)
- [GCC](https://gcc.gnu.org/) (installed via MSYS2 MINGW64)

## How to Use

The project is managed by a `Makefile`. The following commands are available:

- `make run TEST=<test_name>`: Compiles and runs the simulation for the specified testbench. This is the default command.
- `make compile TEST=<test_name>`: Compiles the Verilog code for the specified testbench.
- `make view TEST=<test_name>`: Runs the simulation and opens the waveform in GTKWave.
- `make all`: Runs all testbenches.
- `make clean`: Removes all build artifacts.
- `make help`: Displays a help message.

The `TEST` variable is used to specify the testbench to be used in the simulation. It should be the name of the testbench file in `sim/testbenches`, without the `tb_` prefix. For example, to run `tb_adder.v`, you would use the following command:

```bash
make run TEST=adder
```

## Adding a New Testbench

To add a new testbench, you need to do the following:

1.  Create a new Verilog file in the `sim/testbenches` directory. The file name should start with `tb_`.
2.  Create a new C file in the `src/vpi` directory. The file name should be the same as the testbench file, but with a `.c` extension.
3.  Run the `make` command with the `TEST` variable set to the name of the new testbench.

## VPI

The project uses VPI to interact with the Verilog simulation from C code. The C code in `src/vpi` is compiled into a VPI module (`.vpi`) and linked with the simulation.

The `Makefile` automatically detects the C files in the `src/vpi` directory and compiles them into VPI modules.

## Dependencies

The project has a dependency on the `tiny-regex-c` library, which is automatically built and installed.
