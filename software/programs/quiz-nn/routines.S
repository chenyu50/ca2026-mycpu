// SPDX-License-Identifier: MIT
// quiz-nn: write the routines of Problem E of the quiz here, in RV32I assembly.
// The contracts are in quiz-nn.h; the checks in main.c say what each routine
// must compute, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); a0 and a1 carry the arguments and the results; s0 to s11 and sp
// must come back as they were; a routine may call another one of this file.
// quiz_states (the array of states) is defined by main.c: use
// lui/addi with %hi(quiz_states) and %lo(quiz_states). The tables of the network
// come in through the pointer in a1 of quiz_net.
// Every routine below returns zeros, so every check fails until you replace it.

    .text

    .globl quiz_rank
    .type quiz_rank, @function
quiz_rank:                      # a0 = p * 1197 + o, p = a0, o = a1
    # Form 9*p, then 297*p, then 1197*p using three shift-and-add steps.
    # All additions wrap modulo 2^32, as required for the unsigned result.
    # a0: p, then result; a1: o; t0: 9*p; t1: 297*p.
    slli    t0, a0, 3
    add     t0, t0, a0
    slli    t1, t0, 5
    add     t1, t1, t0
    slli    a0, t1, 2
    add     a0, a0, t0
    add     a0, a0, a1
    ret
    .size quiz_rank, .-quiz_rank

    .globl quiz_slot
    .type quiz_slot, @function
quiz_slot:                      # a0 = quiz_states + 130 * i, i = a0
    # Rewrite 130*i as (i << 7) + (i << 1), then add the array address.
    # Resolve the array symbol at link time instead of hard-coding an address.
    # a0: i, then byte offset, then result; t0: 128*i, then array address.
    slli    t0, a0, 7
    slli    a0, a0, 1
    add     a0, a0, t0
    lui     t0, %hi(quiz_states)
    addi    t0, t0, %lo(quiz_states)
    add     a0, a0, t0
    ret
    .size quiz_slot, .-quiz_slot

    .globl quiz_state_copy
    .type quiz_state_copy, @function
quiz_state_copy:                # element dst = element src, dst = a0, src = a1 (even)
    # Copy 128 bytes in four-word groups, then copy the final two bytes.
    # Even element indices make both addresses word-aligned.
    # a0/a1: destination/source pointers after calculating 130*index.
    # t0: address scratch, then source end pointer for the word copy.
    # t1-t4: four words being copied.

    # Copying an element onto itself needs no memory accesses.
    beq     a0, a1, .Lcopy_done
    slli    t0, a0, 7
    slli    a0, a0, 1
    add     a0, a0, t0
    slli    t0, a1, 7
    slli    a1, a1, 1
    add     a1, a1, t0
    lui     t0, %hi(quiz_states)
    addi    t0, t0, %lo(quiz_states)
    add     a0, a0, t0
    add     a1, a1, t0
    addi    t0, a1, 128

.Lcopy_words:
    lw      t1, 0(a1)
    lw      t2, 4(a1)
    lw      t3, 8(a1)
    lw      t4, 12(a1)
    sw      t1, 0(a0)
    sw      t2, 4(a0)
    sw      t3, 8(a0)
    sw      t4, 12(a0)
    addi    a1, a1, 16
    addi    a0, a0, 16
    bne     a1, t0, .Lcopy_words

    # A halfword copies exactly the last two bytes without touching the next state.
    lhu     t1, 0(a1)
    sh      t1, 0(a0)

.Lcopy_done:
    ret
    .size quiz_state_copy, .-quiz_state_copy

    .globl quiz_mul16
    .type quiz_mul16, @function
quiz_mul16:                     # a0 = a * b, a = a0, b = a1 from -4096 to 4096
    # Scan the magnitude of b with shift-and-add, then restore its sign.
    # Keeping a in two's complement gives the required low 32 product bits.
    # a0: shifted multiplicand, then result; a1: remaining magnitude bits.
    # t0: product accumulator; t1: current multiplier bit; t2: sign mask of b.
    srai    t2, a1, 31
    xor     a1, a1, t2
    sub     a1, a1, t2
    li      t0, 0

    # A zero multiplier returns zero without entering the loop.
    beqz    a1, .Lmul16_done

.Lmul16_loop:
    andi    t1, a1, 1
    beqz    t1, .Lmul16_skip
    add     t0, t0, a0

.Lmul16_skip:
    srli    a1, a1, 1
    slli    a0, a0, 1
    bnez    a1, .Lmul16_loop

.Lmul16_done:
    xor     a0, t0, t2
    sub     a0, a0, t2
    ret
    .size quiz_mul16, .-quiz_mul16

    .globl quiz_net
    .type quiz_net, @function
quiz_net:                       # a0 = the sine of u in Q4.12, u = a0, tables at a1
    # Evaluate eight hidden units using the weights and lookup table at a1.
    # Keep output products unshifted until the final arithmetic shift by 12.
    # s0: u; s1: current W entry; s2: lookup table base; s3: output sum.
    # s4: remaining units; s5: lower lookup value retained across a helper call.
    # t0/t1: activation and lookup address scratch; a0/a1: helper arguments.
    # Save the return address register (ra) and all modified saved registers.
    # The stack pointer (sp) remains aligned to 16 bytes across helper calls.
    addi    sp, sp, -32
    sw      ra, 28(sp)
    sw      s0, 24(sp)
    sw      s1, 20(sp)
    sw      s2, 16(sp)
    sw      s3, 12(sp)
    sw      s4, 8(sp)
    sw      s5, 4(sp)
    mv      s0, a0
    mv      s1, a1
    addi    s2, a1, 50
    lh      s3, 48(a1)
    slli    s3, s3, 12
    li      s4, 8

.Lnet_unit:
    # Form z = floor(W[j]*u / 2^12) + B[j] using signed halfword loads.
    lh      a0, 0(s1)
    mv      a1, s0
    call    quiz_mul16
    srai    t0, a0, 12
    lh      t1, 16(s1)
    add     t0, t0, t1
    li      t1, 16384
    add     t0, t0, t1

    # Clamp the lookup position to 0..32767, keeping i <= 31 and i+1 <= 32.
    bltz    t0, .Lnet_low
    li      t1, 32767
    blt     t1, t0, .Lnet_high
    j       .Lnet_lookup

.Lnet_low:
    li      t0, 0
    j       .Lnet_lookup

.Lnet_high:
    mv      t0, t1

.Lnet_lookup:
    # Interpolate adjacent table values with a 10-bit fractional position.
    # The arithmetic shift preserves floor rounding for a negative difference.
    andi    a1, t0, 1023
    srli    t1, t0, 10
    slli    t1, t1, 1
    add     t1, t1, s2
    lh      s5, 0(t1)
    lh      a0, 2(t1)
    sub     a0, a0, s5
    call    quiz_mul16
    srai    a0, a0, 10
    add     a1, s5, a0

    # Accumulate V[j]*activation without rounding each output product.
    lh      a0, 32(s1)
    call    quiz_mul16
    add     s3, s3, a0
    addi    s1, s1, 2
    addi    s4, s4, -1
    bnez    s4, .Lnet_unit

    srai    a0, s3, 12
    lw      s5, 4(sp)
    lw      s4, 8(sp)
    lw      s3, 12(sp)
    lw      s2, 16(sp)
    lw      s1, 20(sp)
    lw      s0, 24(sp)
    lw      ra, 28(sp)
    addi    sp, sp, 32
    ret
    .size quiz_net, .-quiz_net

    .globl quiz_dfs
    .type quiz_dfs, @function
quiz_dfs:                       # a0 = sum over m = n..0 of (x ^ m), n = a0, x = a1
    # Recurse once per level and add x XOR n while unwinding the calls.
    # Each non-base level keeps its own term and return address in a 16-byte frame.
    # a0: n, then accumulated result; a1: unchanged x; t0: current level's term.
    # Save the return address register (ra) because the recursive call replaces it.
    # Restore the stack pointer (sp) before returning from every allocated frame.

    # The base case returns x directly and makes no deeper call.
    beqz    a0, .Ldfs_base
    addi    sp, sp, -16
    sw      ra, 12(sp)
    xor     t0, a0, a1
    sw      t0, 8(sp)
    addi    a0, a0, -1
    call    quiz_dfs
    lw      t0, 8(sp)
    lw      ra, 12(sp)
    add     a0, a0, t0
    addi    sp, sp, 16
    ret

.Ldfs_base:
    mv      a0, a1
    ret
    .size quiz_dfs, .-quiz_dfs
