// SPDX-License-Identifier: MIT
// MyCPU is freely redistributable under the MIT License. See the file
// "LICENSE" for information on usage and redistribution of this file.

#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

// Repeat the assigned sequence without letting the compiler rearrange it.
int main(void)
{
    uint32_t result;

    bench_mark_start();

    // t0 counts iterations; t1 supplies 7 to both producers.
    // The initial nops separate setup from the first measured sequence.
    __asm__ volatile(
        "    li      t0, 64\n"
        "    li      t1, 7\n"
        "    nop\n"
        "    nop\n"
        "    nop\n"
        "    .globl  t4_hazard_loop\n"
        "t4_hazard_loop:\n"
        "    add     a1, t1, t1\n"
        "    add     a2, t1, t1\n"
        "    add     s0, a1, a2\n"
        "    addi    t0, t0, -1\n"
        "    bnez    t0, t4_hazard_loop\n"
        "    .globl  t4_hazard_end\n"
        "t4_hazard_end:\n"
        "    mv      %0, s0\n"
        : "=r"(result)
        :
        : "t0", "t1", "a1", "a2", "s0", "memory");

    bench_mark_stop();

    printf("result=%u\n", (unsigned) result);
    return result != 28u;
}
