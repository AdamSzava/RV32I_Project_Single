# Single-Cycle RISC-V Processor

A 32-bit single-cycle processor written in SystemVerilog. The core implements 37 RV32I instructions and uses separate instruction and data memories.

## Architecture

| Component | Specification |
| --- | --- |
| [Top-level module](single_cycle_cpu.sv) | `single_cycle_cpu` with `clk` and synchronous active-high `reset` |
| [Register file](reg_file.sv) | 32 × 32 bits, two asynchronous read ports, one synchronous write port. `x0` always reads as zero. |
| [Instruction memory](imem.sv) | 512 B by default (128 × 32 bits), asynchronous read |
| [Data memory](dmem.sv) | 256 B by default (64 × 32 bits), asynchronous read, synchronous write with four byte enables |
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

## References

- [RISC-V Unprivileged ISA — RV32I Base Integer Instruction Set](https://docs.riscv.org/reference/isa/unpriv/rv32.html)
- Sarah L. Harris and David Harris, *Digital Design and Computer Architecture, RISC-V Edition*, Chapter 7.
