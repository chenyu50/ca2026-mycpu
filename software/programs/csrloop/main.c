// SPDX-License-Identifier: MIT
// MyCPU is freely redistributable under the MIT License. See the file
// "LICENSE" for information on usage and redistribution of this file.

#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

// Read the assigned counter once per iteration and immediately use its value.
int main(void)
{
    uint32_t sample;

    bench_mark_start();

    // The local architecture option also permits compilation in no-Zicsr
    // builds. This privileged program is registered to run from T4 onward.
    __asm__ volatile(
        "    .option push\n"
        "    .option arch, +zicsr\n"
        "    li      t0, 64\n"
        "    li      t1, 7\n"
        "    nop\n"
        "    nop\n"
        "    nop\n"
        "    .globl  t4_serial_loop\n"
        "t4_serial_loop:\n"
        "    csrr    a1, mcycle\n"
        "    add     a2, a1, t1\n"
        "    addi    t0, t0, -1\n"
        "    bnez    t0, t4_serial_loop\n"
        "    .globl  t4_serial_end\n"
        "t4_serial_end:\n"
        "    mv      %0, a2\n"
        "    .option pop\n"
        : "=r"(sample)
        :
        : "t0", "t1", "a1", "a2", "memory");

    bench_mark_stop();

    printf("perf: last sample plus 7=%u\n", (unsigned) sample);
    printf("counter loop completed\n");
    return 0;
}
