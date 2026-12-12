// SPDX-License-Identifier: MIT
// quiz-arith: write the routines of Problem C of the quiz here, in RV32I
// assembly. The contracts are in quiz-arith.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// Every routine below returns zeros, so every check fails until you replace it.

    .text

    .globl quiz_mulu
    .type quiz_mulu, @function
quiz_mulu:                      # a0 = a * b modulo 2^32, a = a0, b = a1
    # Unsigned shift-and-add multiplication, retaining the low 32 bits.
    # Scan the smaller operand to reduce the number of iterations.
    # a0: shifted multiplicand; a1: remaining multiplier bits.
    # t0: temporary swap value, then product accumulator.
    # t1: current multiplier bit.
    bgeu    a0, a1, .Lmulu_ready
    mv      t0, a0
    mv      a0, a1
    mv      a1, t0

.Lmulu_ready:
    li      t0, 0
    beqz    a1, .Lmulu_done

.Lmulu_loop:
    andi    t1, a1, 1
    beqz    t1, .Lmulu_skip
    add     t0, t0, a0

.Lmulu_skip:
    srli    a1, a1, 1
    slli    a0, a0, 1
    bnez    a1, .Lmulu_loop

.Lmulu_done:
    mv      a0, t0
    ret
    .size quiz_mulu, .-quiz_mulu

    .globl quiz_qmul15
    .type quiz_qmul15, @function
quiz_qmul15:                    # a0 = a * b in Q15, rounded, a tie away from zero
    # Multiply magnitudes, add 2^14, shift right by 15, then restore the sign.
    # a0: shifted multiplicand magnitude, then signed result.
    # a1: remaining multiplier magnitude bits.
    # t0: temporary sign mask, then biased product accumulator.
    # t1: current multiplier bit; t2: product sign mask; t3: swap value.
    xor     t2, a0, a1
    srai    t2, t2, 31

    srai    t0, a0, 31
    xor     a0, a0, t0
    sub     a0, a0, t0

    srai    t0, a1, 31
    xor     a1, a1, t0
    sub     a1, a1, t0

    bgeu    a0, a1, .Lqmul_ready
    mv      t3, a0
    mv      a0, a1
    mv      a1, t3

.Lqmul_ready:
    # The bias rounds the magnitude; restoring the sign handles negative ties.
    # The specified input range keeps the biased product within 32 bits.
    li      t0, 0x4000
    beqz    a1, .Lqmul_done

.Lqmul_loop:
    andi    t1, a1, 1
    beqz    t1, .Lqmul_skip
    add     t0, t0, a0

.Lqmul_skip:
    srli    a1, a1, 1
    slli    a0, a0, 1
    bnez    a1, .Lqmul_loop

.Lqmul_done:
    srli    a0, t0, 15
    xor     a0, a0, t2
    sub     a0, a0, t2
    ret
    .size quiz_qmul15, .-quiz_qmul15

    .globl quiz_udivmod
    .type quiz_udivmod, @function
quiz_udivmod:                   # a0 = n / d, a1 = n % d (unsigned, d != 0)
    # Unsigned division by aligning the divisor, then subtracting downward.
    # The contract requires a nonzero divisor.
    # a0: dividend on entry, quotient on return.
    # a1: divisor on entry, remainder on return.
    # t0: shifted divisor; t1: remaining dividend; t2: current quotient bit.
    # t3: overflow check or candidate doubled divisor.

    # For d == 1, return quotient n and remainder zero immediately.
    # This fast path skips both the alignment and subtraction loops.
    li      t2, 1
    beq     a1, t2, .Ludiv_one

    mv      t0, a1
    mv      t1, a0
    li      a0, 0
    bltu    t1, t0, .Ludiv_done

.Ludiv_align:
    # Stop before doubling would overflow or exceed the dividend.
    srli    t3, t0, 31
    bnez    t3, .Ludiv_loop
    slli    t3, t0, 1
    bltu    t1, t3, .Ludiv_loop
    mv      t0, t3
    slli    t2, t2, 1
    j       .Ludiv_align

.Ludiv_loop:
    bltu    t1, t0, .Ludiv_next
    sub     t1, t1, t0
    or      a0, a0, t2

.Ludiv_next:
    srli    t0, t0, 1
    srli    t2, t2, 1
    bnez    t2, .Ludiv_loop

.Ludiv_done:
    mv      a1, t1
    ret

.Ludiv_one:
    li      a1, 0
    ret
    .size quiz_udivmod, .-quiz_udivmod

    .globl quiz_isqrt
    .type quiz_isqrt, @function
quiz_isqrt:                     # a0 = floor(sqrt(x)), a1 = x - a0 * a0
    # Compute the integer square root using a restoring base-4 algorithm.
    # Each iteration resolves one root bit using two input bits.
    # a0: input value, then partial root state, then floor(sqrt(input)).
    # a1: evolving remainder, returned as input minus root squared.
    # t0: current power of four; t1: trial subtraction value.
    mv      a1, a0
    li      a0, 0
    beqz    a1, .Lisqrt_done
    li      t0, 0x40000000

.Lisqrt_align:
    bgeu    a1, t0, .Lisqrt_loop
    srli    t0, t0, 2
    j       .Lisqrt_align

.Lisqrt_loop:
    add     t1, a0, t0
    srli    a0, a0, 1
    bltu    a1, t1, .Lisqrt_next
    sub     a1, a1, t1
    add     a0, a0, t0

.Lisqrt_next:
    srli    t0, t0, 2
    bnez    t0, .Lisqrt_loop

.Lisqrt_done:
    ret
    .size quiz_isqrt, .-quiz_isqrt

    .globl quiz_smin
    .type quiz_smin, @function
quiz_smin:                      # a0 = the smaller of a0 and a1 (signed)
    # Select the smaller signed operand without a conditional branch.
    # A signed comparison produces a mask; XOR selects the differing bits.
    # a0: first operand, then result; a1: second operand.
    # t0: all-one mask when a0 < a1, otherwise zero.
    # t1: operand differences, then masked differences.
    slt     t0, a0, a1
    neg     t0, t0
    xor     t1, a0, a1
    and     t1, t1, t0
    xor     a0, a1, t1
    ret
    .size quiz_smin, .-quiz_smin

    .globl quiz_clz5
    .type quiz_clz5, @function
quiz_clz5:                      # a0 = the leading zeros of a0 (a0 != 0)
    # Count leading zeros by narrowing the search in groups of 16, 8, 4, 2, 1.
    # The contract requires a nonzero input.
    # a0: input shifted toward the most significant bit, then result.
    # t0: accumulated zero count; t1: current upper-bit test or final increment.
    li      t0, 0

    srli    t1, a0, 16
    bnez    t1, .Lclz_8
    addi    t0, t0, 16
    slli    a0, a0, 16

.Lclz_8:
    srli    t1, a0, 24
    bnez    t1, .Lclz_4
    addi    t0, t0, 8
    slli    a0, a0, 8

.Lclz_4:
    srli    t1, a0, 28
    bnez    t1, .Lclz_2
    addi    t0, t0, 4
    slli    a0, a0, 4

.Lclz_2:
    srli    t1, a0, 30
    bnez    t1, .Lclz_1
    addi    t0, t0, 2
    slli    a0, a0, 2

.Lclz_1:
    srli    t1, a0, 31
    xori    t1, t1, 1
    add     a0, t0, t1
    ret
    .size quiz_clz5, .-quiz_clz5
