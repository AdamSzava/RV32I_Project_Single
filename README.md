# Single-Cycle RISC-V Processor

A 32-bit single-cycle processor written in SystemVerilog. The core implements 37 RV32I instructions and can run an example program.

## Architecture

| Component | Specification |
| --- | --- |
| [Top-level module](single_cycle_cpu.sv) | `single_cycle_cpu` with `clk` and `reset` |
| [Register file](reg_file.sv) | 32 × 32 bits, two asynchronous read ports, one synchronous write port. `x0` always reads as zero. |
| [Instruction memory](imem.sv) | 4 KiB by default (1024 × 32 bits), asynchronous read |
| [Data memory](dmem.sv) | 4 KiB by default (1024 × 32 bits), asynchronous read, synchronous write with four byte enables to handle `sb` and `sh` |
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

## Verification

The processor was verified using directed, self-checking
SystemVerilog testbenches in Questa Altera FPGA Starter
Edition (2025.2), alongside static RTL analysis using
Verilator (5.032).

Verification was performed at both the component and
processor levels:

| Component | Verification method | Result |
|---|---|---|
| ALU | Directed unit testing | 41/41 passed |
| Register file | Directed unit testing | 38/38 passed |
| Processor | Program-based integration testing | 7/7 passed |
| RTL linting | Verilator static analysis | PASS |

The ALU testbench checks all implemented operations,
including arithmetic boundary cases, signed and unsigned
comparisons, shift amounts, and zero flag behaviour.

The register file testbench verifies register addressing,
dual-port asynchronous reads, synchronous writes,
write-enable behaviour, and the architectural zero register.

The processor-level testbench executes the Sieve of
Eratosthenes and automatically verifies the resulting
register values, data memory contents, and final program
counter.

All 86 directed simulation checks passed with zero failures.

[Verification Report](.Reports/RV32I_Verification_Summary.pdf)

## Datapath

[View the processor datapath diagram](Datapath_Figure.pdf).

## Demonstration program: Sieve of Eratosthenes

`prime_sieve.S` finds all primes below 256 using the Sieve of Eratosthenes. It marks composite numbers in an array, stores the primes as halfwords and calculates their count and sum. The program exercises arithmetic, conditional branches, subroutine calls, and byte, halfword and word memory accesses using only RV32I instructions.

| Result | Register | Expected value |
| --- | --- | ---: |
| Prime count | `x10` | 54 |
| Sum of primes | `x11` | 6081 |
| Largest prime | `x12` | 251 |

The corresponding machine code is in `riscvtest.txt`. The program requires at least 524 bytes of data memory and terminates after 3,257 instructions

## References

- [RISC-V Unprivileged ISA — RV32I Base Integer Instruction Set](https://docs.riscv.org/reference/isa/unpriv/rv32.html)
- Sarah L. Harris and David Harris, *Digital Design and Computer Architecture, RISC-V Edition*, Chapter 7.
