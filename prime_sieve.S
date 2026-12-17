# Sieve of Eratosthenes, RV32I only
# Program entry: PC = 0
# Data memory (byte addresses):
#   0x000-0x0ff : composite flags (one byte per integer)
#   0x100-0x16b : 54 prime numbers (one halfword per prime)
#   0x200       : prime count (54)
#   0x204       : prime sum (6081)
#   0x208       : largest prime (251)
# No stack, extensions, environment calls, or interrupts required.

    .section .text
    .globl _start
_start:
    addi x2,  x0, 256         # exclusive upper bound
    addi x3,  x0, 1           # composite marker
    addi x4,  x0, 0           # byte index

clear_flags:
    sb   x0,  0(x4)
    addi x4,  x4, 1
    bltu x4,  x2, clear_flags

    sb   x3,  0(x0)           # 0 and 1 are not prime
    sb   x3,  1(x0)
    addi x5,  x0, 2           # candidate prime
    addi x6,  x0, 16          # only p < sqrt(256) needed

sieve:
    lbu  x7,  0(x5)
    bne  x7,  x0, next_candidate
    jal  x1,  mark_multiples

next_candidate:
    addi x5,  x5, 1
    bltu x5,  x6, sieve

    addi x5,  x0, 2           # search from 2
    addi x8,  x0, 256         # output pointer
    addi x10, x0, 0           # prime count

collect:
    lbu  x7,  0(x5)
    bne  x7,  x0, advance
    sh   x5,  0(x8)           # append prime to halfword array
    addi x8,  x8, 2
    addi x10, x10, 1

advance:
    addi x5,  x5, 1
    bltu x5,  x2, collect

    addi x9,  x0, 256         # read pointer
    addi x11, x0, 0           # sum
    addi x12, x0, 0           # most recently read prime

sum_primes:
    lhu  x12, 0(x9)
    add  x11, x11, x12
    addi x9,  x9, 2
    bltu x9,  x8, sum_primes

    sw   x10, 512(x0)
    sw   x11, 516(x0)
    sw   x12, 520(x0)

done:
    jal  x0, done             # stable terminal state

# Mark multiples of x5 starting at 2*x5.
# Clobbers x13; x1 contains the return address.
mark_multiples:
    slli x13, x5, 1

mark_loop:
    sb   x3,  0(x13)
    add  x13, x13, x5
    bltu x13, x2, mark_loop
    jalr x0,  0(x1)
