# T1 Q1 UART console measurements

I ran `strings` with `CONSOLE_UART=1`, using the same `build/uart/sw/mycpu/rv32i/strings.elf` for both UART dividers. The predictions were committed and pushed before the runs: `48e29ad` for divider 28 and `fc7f13c` for divider 56.

| Console | UART divider | Cycles | Retired instructions |
| --- | --- | ---: | ---: |
| SimCtrl | Not used | 33624 | 33624 |
| UART | 28 | 79948 | 79948 |
| UART | 56 | 137348 | 137348 |

The divider 28 run took 46324 more cycles and retired 46324 more instructions than the SimCtrl run.

For divider 56, I predicted about 160000 cycles and retired instructions. The actual result was 137348 for both, which is 22652 below that estimate and 57400 above the divider 28 result.

My doubling estimate was too high. I doubled the whole first run, including work that stays the same when the divider changes. The amount of status polling also depends on when the transmit FIFO fills.

Both UART runs have equal cycle and instruction counts, so the reported runs have 0 cycles without a retired instruction. This agrees with my hardware wait prediction.

In `software/runtime/uart.c`, `uart_putc` checks STATUS until the UART can accept a byte, then writes TXDATA. The checking loop keeps executing and retiring instructions. The extra instructions come from the UART output path, including the helper and status polling. I have not counted the polling iterations separately.

If the program writes TXDATA without checking STATUS first, I expect fewer retired instructions because the polling instructions are removed. When the FIFO is full, the UART holds the store until it can accept the byte. Those waiting cycles do not retire an instruction, so cycles can become greater than instret. I have not measured the total counts for that version.

Exercise 1.6 keeps the memory access unfinished until its response is valid. Exercise 1.7 must return the response from the selected UART device. While the store is waiting, the CPU does not commit it, and Exercise 1.1 keeps the program counter unchanged. Together with the UART holding a full-FIFO write, these rules keep the same store pending until its byte is accepted.

The output from both UART runs matches `software/programs/strings/expected.txt`, including `checksum=0x8d1ff097`.

I used these commands from the repository root.

    make -C software strings PLATFORM=mycpu ARCH=rv32i CONSOLE_UART=1 BUILD=../build/uart
    make -C 1-single-cycle sim UART_DIVIDER=28 ELF=../build/uart/sw/mycpu/rv32i/strings.elf
    make -C 1-single-cycle sim UART_DIVIDER=56 ELF=../build/uart/sw/mycpu/rv32i/strings.elf
