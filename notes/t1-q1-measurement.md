# T1 Q1 First UART measurement

I ran `strings` with `CONSOLE_UART=1` and `UART_DIVIDER=28`, using the separate `build/uart` build. My prediction was committed and pushed in `48e29adb5b67d288c51850819a225909ba03cf8b` before this run.

| Console | UART divider | Cycles | Retired instructions |
| --- | --- | ---: | ---: |
| SimCtrl | Not used | 33624 | 33624 |
| UART | 28 | 79948 | 79948 |

The UART run took 46324 more cycles and retired 46324 more instructions. The two counters are equal, so the reported run has 0 cycles without a retired instruction. This agrees with my hardware wait prediction.

The extra instructions come from the UART output path, including the helper and status checking. I have not counted the polling iterations separately.

The output matches `software/programs/strings/expected.txt`, including `checksum=0x8d1ff097`.

I used these commands from the repository root.

    make -C software strings PLATFORM=mycpu ARCH=rv32i CONSOLE_UART=1 BUILD=../build/uart
    make -C 1-single-cycle sim UART_DIVIDER=28 ELF=../build/uart/sw/mycpu/rv32i/strings.elf
