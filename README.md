# Single-Cycle RISC-V Processor

A 32-bit single-cycle processor written in SystemVerilog. The core implements 37 RV32I instructions and uses separate instruction and data memories.

## Architecture

| Component | Specification |
| --- | --- |
| [Top-level module](single_cycle_cpu.sv) | `single_cycle_cpu` with `clk` and synchronous active-high `reset` |
| [Register file](reg_file.sv) | 32 × 32 bits, two asynchronous read ports, one synchronous write port. `x0` always reads as zero. |
| [Instruction memory](imem.sv) | 4 KiB by default (1024 × 32 bits), asynchronous read |
| [Data memory](dmem.sv) | 4 KiB by default (1024 × 32 bits), asynchronous read, synchronous write with four byte enables |
| [Quartus target](RV32I_Project.qsf) | Intel MAX 10 · `10M50DAF484C7G` |

## Implemented instructions

| Group | Instructions |
| --- | --- |
| Register–register | `ADD` `SUB` `SLL` `SLT` `SLTU` `XOR` `SRL` `SRA` `OR` `AND` |
| Register–immediate | `ADDI` `SLLI` `SLTI` `SLTIU` `XORI` `SRLI` `SRAI` `ORI` `ANDI` |
| Upper immediate | `LUI` `AUIPC` |
| Branches | `BEQ` `BNE` `BLT` `BGE` `BLTU` `BGEU` |
| Jumps | `JAL` `JALR` |
| Loads | `LB` `LH` `LW` `LBU` `LHU` |
| Stores | `SB` `SH` `SW` |

The core omits `FENCE`, `ECALL` and `EBREAK`.

## Datapath

[View the processor datapath diagram](Datapath_Figure.pdf).

## Demonstration program: Sieve of Eratosthenes

`prime_sieve.S` finds all primes below 256 using the Sieve of Eratosthenes. It marks composite numbers in a byte array, stores the primes as halfwords and calculates their count and sum. The program exercises arithmetic, conditional branches, subroutine calls, and byte, halfword and word memory accesses using only RV32I instructions.

| Result | Register | Expected value |
| --- | --- | ---: |
| Prime count | `x10` | 54 |
| Sum of primes | `x11` | 6081 |
| Largest prime | `x12` | 251 |

The corresponding machine code is in `riscvtest.txt`. The program requires at least 524 bytes of data memory and reaches its terminal loop after 3,257 instructions.

## Verification

The top-level testbench (`single_cycle_cpu_tb.sv`) automatically
checks the processor against a separate SystemVerilog model of
the RV32I instruction set.

For each executed instruction, the model calculates the expected
result and compares it against the processor's actual behaviour,
including:

- The current and next program counter.
- Register contents, destination registers, and write enables.
- Memory addresses, stored values, and byte write enables.
- Sign extension and zero extension of loaded data.
- Handling of misaligned memory accesses.

The testbench runs four sets of tests:

1. Directed tests covering all 37 implemented instructions,
   including arithmetic overflow, negative immediates, all
   branch conditions, and byte and halfword accesses.
2. 128 randomized arithmetic and logical test cases.
3. 64 randomized load and store test cases.
4. The Sieve of Eratosthenes program, checking the computed
   prime numbers and final results in memory.

The testbench also tracks which instructions and branch outcomes
have been tested. If an incorrect result is detected, the simulation
stops and reports the instruction address, machine code, actual
value, and expected value.

## References

- [RISC-V Unprivileged ISA — RV32I Base Integer Instruction Set](https://docs.riscv.org/reference/isa/unpriv/rv32.html)
- Sarah L. Harris and David Harris, *Digital Design and Computer Architecture, RISC-V Edition*, Chapter 7.
