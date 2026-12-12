// SPDX-License-Identifier: MIT
// quiz-sine: write the routines of Problem D of the quiz here, in RV32I
// assembly. The contracts are in quiz-sine.h; the checks in main.c say what each
// routine must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// The harness gives no table: the coefficients A, B and C of quiz_sinq are yours
// to derive and to place (quiz-sine.h says how), and so is Q = 1024.
// Every routine below returns zeros, so every check fails until you replace it.

    .text

    .globl quiz_f32_to_bf16
    .type quiz_f32_to_bf16, @function
quiz_f32_to_bf16:               # a0 = the BF16 pattern of the binary32 pattern a0 (no NaN)
    # Round to nearest, ties to even, then retain the upper 16 bits.
    # The bias is 0x7FFF plus the least significant retained bit.
    # a0: input binary32 bits, then zero-extended BF16 bits.
    # t0: least significant retained bit; t1: fixed rounding bias.
    srli    t0, a0, 16
    andi    t0, t0, 1
    li      t1, 0x7FFF
    add     a0, a0, t1
    add     a0, a0, t0
    srli    a0, a0, 16
    ret
    .size quiz_f32_to_bf16, .-quiz_f32_to_bf16

    .globl quiz_fold
    .type quiz_fold, @function
quiz_fold:                      # a0 = r (0 to Q), a1 = 1 when the sine of the angle a0 is negative
    # Reduce the angle modulo a half turn and mirror its second quarter.
    # Reading the original half-turn bit also handles negative input angles.
    # a0: input angle, then folded angle in 0..1024.
    # a1: sine sign bit; t0: quarter-turn or half-turn constant.
    srli    a1, a0, 11
    andi    a1, a1, 1
    andi    a0, a0, 0x7FF
    li      t0, 1024

    # Angles already in the first quarter need no reflection.
    bgeu    t0, a0, .Lfold_done
    li      t0, 2048
    sub     a0, t0, a0

.Lfold_done:
    ret
    .size quiz_fold, .-quiz_fold

    .globl quiz_mulq15
    .type quiz_mulq15, @function
quiz_mulq15:                    # a0 = (a0 * a1) >> 15, unsigned, the product below 2^32
    # Multiply unsigned operands with shift-and-add, then floor to Q15.
    # Scan the smaller operand to reduce iterations; the full product fits 32 bits.
    # a0: shifted multiplicand, then result; a1: remaining multiplier bits.
    # t0: temporary swap value, then product accumulator.
    # t1: current multiplier bit.
    bgeu    a0, a1, .Lmulq_ready
    mv      t0, a0
    mv      a0, a1
    mv      a1, t0

.Lmulq_ready:
    li      t0, 0

    # A zero multiplier returns zero without entering the multiplication loop.
    beqz    a1, .Lmulq_done

.Lmulq_loop:
    andi    t1, a1, 1
    beqz    t1, .Lmulq_skip
    add     t0, t0, a0

.Lmulq_skip:
    srli    a1, a1, 1
    slli    a0, a0, 1
    bnez    a1, .Lmulq_loop

.Lmulq_done:
    srli    a0, t0, 15
    ret
    .size quiz_mulq15, .-quiz_mulq15

    .globl quiz_sinq
    .type quiz_sinq, @function
quiz_sinq:                      # a0 = P(x / Q) in Q15, x = a0 from 0 to Q
    # Evaluate the specified Horner steps, flooring every Q15 product.
    # A = 51421; B - C = 18653 and 3B - 5C = 51421 give B = 20922, C = 2269.
    # a0/a1: helper arguments; a0 also carries each helper result.
    # s0: u; s1: u squared in Q15; t0: coefficient for the next subtraction.
    # Calls overwrite the return address register (ra), so save it and s0/s1.
    # The stack pointer (sp) stays aligned to 16 bytes across all helper calls.
    addi    sp, sp, -16
    sw      ra, 12(sp)
    sw      s0, 8(sp)
    sw      s1, 4(sp)

    # Convert x to u = x / 1024 in Q15, then calculate u2.
    slli    s0, a0, 5
    mv      a0, s0
    mv      a1, s0
    call    quiz_mulq15
    mv      s1, a0

    # Calculate t = B - floor(C * u2 / 2^15).
    li      a0, 2269
    mv      a1, s1
    call    quiz_mulq15
    li      t0, 20922
    sub     a1, t0, a0

    # Calculate t = A - floor(u2 * t / 2^15).
    mv      a0, s1
    call    quiz_mulq15
    li      t0, 51421
    sub     a1, t0, a0

    # Calculate p = floor(u * t / 2^15).
    mv      a0, s0
    call    quiz_mulq15

    lw      s1, 4(sp)
    lw      s0, 8(sp)
    lw      ra, 12(sp)
    addi    sp, sp, 16
    ret
    .size quiz_sinq, .-quiz_sinq
