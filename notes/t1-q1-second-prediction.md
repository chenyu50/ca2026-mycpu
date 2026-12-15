# T1 Q1 Prediction for UART divider 56

I choose `UART_DIVIDER=56` for the second run because it is twice 28. I will use the same `build/uart/sw/mycpu/rv32i/strings.elf`.

The first UART run had 79948 cycles and 79948 retired instructions. For the next run, I use twice that result, which is 159896. My rough prediction is **about 160000 cycles and about 160000 retired instructions**.

This is a simple doubling estimate based on the first run. Some work in the program stays the same when the divider changes, so the measured total may differ from this estimate.

I still expect **0 hardware wait cycles** because the program checks STATUS before writing TXDATA. Extra polling takes more instructions, so both counters should grow together.

I will commit and push this prediction before running with divider 56.
