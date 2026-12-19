# T3 Q3 Counter loop measurements

I ran both `counterloop` builds with `DIV_LATENCY=34` and `TICK_DIVISOR=1`, after pushing the prediction in `5b65836`. Both returned `work: 003c485c`, and both passed the partition check. Their existing retire logs also passed the golden checker.

| Counter over the measured region | Original freeze | Freeze one instruction later | Difference |
|---|---:|---:|---:|
| mcycle | 1420 | 1421 | +1 |
| minstret | 332 | 333 | +1 |
| Event 1: divider busy | 1088 | 1088 | 0 |
| Event 2: taken branch or jump | 33 | 33 | 0 |
| Event 3: trap taken | 0 | 0 | 0 |
| Event 4: load-use stall | 0 | 0 | 0 |
| Event 5: flush bubble | 0 | 0 | 0 |
| Event 6: I-side wait | 0 | 0 | 0 |
| Event 7: D-side wait | 0 | 0 | 0 |
| Event 8: other | 0 | 0 | 0 |

Event n is selected on `mhpmcounter<n + 2>`. The program freezes all counters, sets the events, clears the counters, releases them for the call and freezes them before printing.

My prediction of event 2 = 33 matched: the call at `0x80000140` and the return at `0x8000008c` each count once, and the branch at `0x80000088` is taken 31 times. The 32 unsigned divisions contribute `32 × 34 = 1088` waiting cycles to event 1.

The disassembly accounts for 332 retired instructions in the region: one call, eight setup instructions, ten loop instructions repeated 32 times, one return, one move and the final freeze instruction. That gives `1 + 8 + 320 + 1 + 1 + 1 = 332`. Adding the divider waits gives `332 + 1088 = 1420` cycles.

The release write at `0x8000013c` still sees the old inhibit value, so it is not counted. The final freeze at `0x80000148` sees the counters enabled and is counted. The delayed build keeps the same release, call and move, inserts a `nop` at `0x80000148`, then freezes at `0x8000014c`. The new instruction retires in one cycle and raises none of the eight events. This matches the measured +1 for both main counters and no change to any event.

The partition holds in both cases:

```text
1420 - 332 = 1088 = event 1 + event 4 + event 5 + event 6 + event 7 + event 8
1421 - 333 = 1088 = event 1 + event 4 + event 5 + event 6 + event 7 + event 8
```

The whole-program counts include printing and startup, outside this frozen region:

| Build | Whole-run cycles | Whole-run instret |
|---|---:|---:|
| Original | 13964 | 11108 |
| Delayed | 13965 | 11109 |

I used these commands from the repository root:

```bash
make -C software counterloop PLATFORM=mycpu ARCH=rv32im_zicsr BUILD=../build/t3-questions
make -C software counterloop PLATFORM=mycpu ARCH=rv32im_zicsr BUILD=../build/t3-q3-delay CFLAGS_counterloop=-DDELAY_FREEZE=1
make -C 3-csr-trap sim ARCH=rv32im_zicsr DIV_LATENCY=34 TICK_DIVISOR=1 MUTANT= MAX_CYCLES=1000000 ELF=../build/t3-questions/sw/mycpu/rv32im_zicsr/counterloop.elf SIM_ARGS="+retire-log=../build/t3-q3/baseline.log"
make -C 3-csr-trap sim ARCH=rv32im_zicsr DIV_LATENCY=34 TICK_DIVISOR=1 MUTANT= MAX_CYCLES=1000000 ELF=../build/t3-q3-delay/sw/mycpu/rv32im_zicsr/counterloop.elf SIM_ARGS="+retire-log=../build/t3-q3/delayed.log"
```
