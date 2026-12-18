// SPDX-License-Identifier: MIT
// Measure special-case division costs on both T2 models.

    .section .text.start,"ax",@progbits
    .balign 4
    .globl _start
    .type _start, @function

_start:
    # Temporary registers t0 and t1 hold the dividend and divisor.
    # Keep the four divide-by-zero results in t2 through t5.
    li      t0, 123
    li      t1, 0
    div     t2, t0, t1
    divu    t3, t0, t1
    rem     t4, t0, t1
    remu    t5, t0, t1

    # Test the signed overflow case for both quotient and remainder.
    li      t0, 0x80000000
    li      t1, -1
    div     t2, t0, t1
    rem     t3, t0, t1

    # Write exit code zero to the simulation control device.
    li      t6, 0x10001000
    sw      zero, 0(t6)

.Lstop:
    j       .Lstop

    .size _start, .-_start
    .section .note.GNU-stack,"",@progbits
