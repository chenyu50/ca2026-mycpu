// SPDX-License-Identifier: MIT
// Compare stores to a VGA palette entry with stores to one RAM word.

#include <mmio.h>
#include <stdint.h>
#include <stdio.h>

#define STORE_COUNT 64u

static volatile uint32_t ram_word;

__attribute__((noinline, noclone)) static void store_loop(
    volatile uint32_t *target)
{
    for (uint32_t i = 0; i < STORE_COUNT; i++)
        *target = i;
}

int main(void)
{
    volatile uint32_t *palette =
        (volatile uint32_t *) (VGA_BASE + VGA_PALETTE + 4u);

    bench_mark_start();
    store_loop(palette);
    bench_mark_stop();
    printf("device stores=64\n");

    bench_mark_start();
    store_loop(&ram_word);
    bench_mark_stop();
    printf("ram stores=64\n");

    uint32_t device_value = *palette;
    uint32_t ram_value = ram_word;
    printf("device=%u ram=%u\n", (unsigned) device_value, (unsigned) ram_value);
    return device_value != STORE_COUNT - 1u || ram_value != STORE_COUNT - 1u;
}
