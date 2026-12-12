// SPDX-License-Identifier: MIT
// quiz-enc: write the instruction builders of Problem A of the quiz here, in RV32I
// assembly. The contracts are in quiz-enc.h; the checks in main.c say what each
// routine must return, and `make -C <task> quiz` prints what it costs.
//
// Rules: base RV32I only (no M, no CSR, no ecall: scripts/quiz-check.py reads this
// object file); the arguments are in a0, a1, ... and the word comes back in a0; s0 to
// s11 and sp must come back as they were; a routine may call another one of this file.
// Every routine below returns zero, so every check fails until you replace it.

    .text

    .globl quiz_mk_i
    .type quiz_mk_i, @function
quiz_mk_i:                      # a0 = opcode, a1 = funct3, a2 = rd, a3 = rs1, a4 = imm (12 bits)
    # Place the I-format fields in their instruction bit positions.
    # Shifting imm left by 20 discards all input bits above bit 11.
    # a0: opcode, then instruction word; a1-a4: fields shifted into position.
    slli    a1, a1, 12
    slli    a2, a2, 7
    slli    a3, a3, 15
    slli    a4, a4, 20
    or      a0, a0, a1
    or      a0, a0, a2
    or      a0, a0, a3
    or      a0, a0, a4
    ret
    .size quiz_mk_i, .-quiz_mk_i

    .globl quiz_mk_s
    .type quiz_mk_s, @function
quiz_mk_s:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = imm (-2048 to 2047)
    # Split the immediate into imm[11:5] at bits 31:25 and imm[4:0] at bits 11:7.
    # The shifts and mask discard input bits that the instruction does not store.
    # a0: funct3, then instruction word; a1/a2: shifted source-register fields.
    # a3: original immediate; t0/t1: upper/lower immediate fields.
    srli    t0, a3, 5
    slli    t0, t0, 25
    andi    t1, a3, 31
    slli    t1, t1, 7
    slli    a0, a0, 12
    slli    a1, a1, 15
    slli    a2, a2, 20
    or      a0, a0, a1
    or      a0, a0, a2
    or      a0, a0, t0
    or      a0, a0, t1
    ori     a0, a0, 0x23
    ret
    .size quiz_mk_s, .-quiz_mk_s

    .globl quiz_mk_b
    .type quiz_mk_b, @function
quiz_mk_b:                      # a0 = funct3, a1 = rs1, a2 = rs2, a3 = off (even, -4096 to 4094)
    # Pack the B-format offset into two separated immediate fields.
    # Offset bit 0 is omitted because the byte offset is even.
    # a0: funct3, then instruction word; a1/a2: shifted source-register fields.
    # a3: original offset; t0: instruction bits 31:25; t1: instruction bits 11:7.
    # t2: extracted off[11] for the lower immediate field.

    # Place off[10:5] at bits 30:25 and off[12] at bit 31.
    andi    t0, a3, 0x7E0
    slli    t0, t0, 20
    srli    t1, a3, 12
    slli    t1, t1, 31
    or      t0, t0, t1

    # Join off[4:1] and off[11] before shifting the whole lower field into place.
    andi    t1, a3, 0x1E
    srli    t2, a3, 11
    andi    t2, t2, 1
    or      t1, t1, t2
    slli    t1, t1, 7

    slli    a0, a0, 12
    slli    a1, a1, 15
    slli    a2, a2, 20
    or      a0, a0, a1
    or      a0, a0, a2
    or      a0, a0, t0
    or      a0, a0, t1
    ori     a0, a0, 0x63
    ret
    .size quiz_mk_b, .-quiz_mk_b

    .globl quiz_mk_j
    .type quiz_mk_j, @function
quiz_mk_j:                      # a0 = rd, a1 = off (even, -1048576 to 1048574)
    # Place off[20], off[10:1], off[11], and off[19:12] in the J-format word.
    # Extract off[20] directly so unrelated high input bits cannot enter the word.
    # a0: destination register, then instruction word; a1: original byte offset.
    # t0: sign field; t1: combined off[10:1] and off[11] field.
    # t2: extracted bit, then mask and value for the middle field.
    srli    t0, a1, 20
    slli    t0, t0, 31

    # Join off[10:1] and off[11], then place them together at bits 30:20.
    andi    t1, a1, 0x7FE
    srli    t2, a1, 11
    andi    t2, t2, 1
    or      t1, t1, t2
    slli    t1, t1, 20

    li      t2, 0xFF000
    and     t2, a1, t2
    slli    a0, a0, 7
    or      a0, a0, t0
    or      a0, a0, t1
    or      a0, a0, t2
    ori     a0, a0, 0x6F
    ret
    .size quiz_mk_j, .-quiz_mk_j

    .globl quiz_mk_u
    .type quiz_mk_u, @function
quiz_mk_u:                      # a0 = opcode (lui 0x37, auipc 0x17), a1 = rd, a2 = imm20
    # Shift the supplied 20-bit field into bits 31:12; it is not a byte address.
    # The shift discards any input bits above bit 19.
    # a0: opcode, then instruction word; a1: shifted rd; a2: shifted immediate.
    slli    a1, a1, 7
    slli    a2, a2, 12
    or      a0, a0, a1
    or      a0, a0, a2
    ret
    .size quiz_mk_u, .-quiz_mk_u
