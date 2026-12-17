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

## Datapath

- The [decoder](decoder.sv) extracts instruction fields and reconstructs immediates. The [control unit](control.sv) selects the ALU operation, memory access mode and writeback source.
- [Branch logic](branch_logic.sv) uses the [ALU](alu.sv) zero flag after subtraction or a signed or unsigned comparison. A separate adder computes the next PC.
- The [load/store unit](lsu.sv) handles little-endian byte selection, sign and zero extension, and store masks. Misaligned loads and stores suppress the corresponding register or memory write without raising a trap.

## Testbenches

- [alu_tb.sv](alu_tb.sv) checks the result and zero flag for all ten ALU operations and six unused control codes.
- [single_cycle_cpu_tb.sv](single_cycle_cpu_tb.sv) runs the [memory test program](riscvtest.txt) for 300 cycles and prints `x10`. The expected value is `0xCCDDCCDD`.
