# T5.Q2 measurement: RAM wait states

The prediction is preserved in `notes/t5-q2.md`, commit `5582a1adb174645a0b45be097444981b54d76c16`, which was pushed before any run with added RAM waits. The measured source revision is `1c3338d3f88462b00048921a1dd1a8eb1bc9e317`. I use the assigned `qrcode-table-Q`, `RAM_WAIT=4`, and choose `Forward`, `rv32im_zicsr`, `DIV_LATENCY=34`, `TICK_DIVISOR=1`, `SYNC_READ=1`, with no mutant.

```bash
make -C 5-soc bench-one \
  VARIANT=Forward ARCH=rv32im_zicsr \
  DIV_LATENCY=34 TICK_DIVISOR=1 SYNC_READ=1 RAM_WAIT=4 MUTANT= \
  BENCH_OUT=../build/t5-q2.csv \
  2>&1 | tee build/t5-q2/bench-one.log
```

The separate CSV has 10 successful rows. The assigned row is compared with my prediction below; the middle column is the same workload in the normal T5 report.

| HPM quantity | T5 wait 0 measured | Wait 4 predicted | Wait 4 measured |
|---|---:|---:|---:|
| instret | 825502 | 825502 | 825502 |
| event 1 | 133824 | 133824 | 133824 |
| event 2 | 108706 | 108706 | 108706 |
| event 3 | 0 | 0 | 0 |
| event 4 | 56218 | 56218 | 56218 |
| event 5 | 217412 | 217412 | 217412 |
| event 6 | 108706 | 3410714 | 2690246 |
| event 7 | 171972 | 859860 | 859860 |
| event 8 | 34 | 34 | 0 |
| cycles | 1513668 | 5503564 | 4783062 |

I predicted HPM CPI `5503564 / 825502 = 6.667`; the measurement is `4783062 / 825502 = 5.794`. The shorter printed interval is `4783012 cycles / 825486 instructions`, also CPI `5.794`. The measured HPM partition adds up exactly; events 2 and 3 are outside that sum.

The estimate is 720502 cycles too high: event 6 is lower by 720468 and event 8 by 34. Events 1 through 5, the instruction count and event 7 match the prediction. All data accesses are RAM accesses, so event 7 is exactly `5 * (127552 loads + 44420 stores) = 859860`.

My `4 * 825502` fetch estimate treats every useful instruction's extra wait as a separate cost. Prefetch and existing execution or data waits can cover part of those waits, and the classifier counts only one partition event per cycle, with D-side waits ahead of I-side waits and Other. Therefore keeping the previous events and adding every fetch delay separately overcounts. The measured Other count is zero rather than 34. Retired instructions are also not a count of all AR requests: redirects may discard fetches. I have not counted every instruction AR transfer, so I cannot split the net 720468-cycle correction exactly between these effects.

For the waveform, I first retained a complete retire trace to find the Q region, then captured a short window:

```bash
make -C 5-soc sim \
  VARIANT=Forward ARCH=rv32im_zicsr \
  DIV_LATENCY=34 TICK_DIVISOR=1 SYNC_READ=1 RAM_WAIT=4 MUTANT= \
  MAX_CYCLES=50000000 \
  ELF=../build/sw/mycpu/rv32im_zicsr/qrcode.elf \
  SIM_ARGS="+retire-log=../build/t5-q2/qrcode-w4.log" \
  2>&1 | tee build/t5-q2/qrcode-w4-run.txt

gzip -n build/t5-q2/qrcode-w4.log

make -C 5-soc sim \
  VARIANT=Forward ARCH=rv32im_zicsr \
  DIV_LATENCY=34 TICK_DIVISOR=1 SYNC_READ=1 RAM_WAIT=4 MUTANT= \
  MAX_CYCLES=7626140 \
  ELF=../build/sw/mycpu/rv32im_zicsr/qrcode.elf \
  SIM_ARGS="+trace=../build/t5-q2/q2-window.fst +trace-start=7626070" \
  2>&1 | tee build/t5-q2/q2-window-run.txt
```

The full run finishes with `18676508 cycles / 3217207 instructions`. The short capture deliberately stops at cycle 7626140 with a timeout and 1314644 retired instructions; it is not a second complete benchmark result.

My screenshot uses the instruction RAM's `TOP.SimTop.ram.read` AR/R signals, the data master's `TOP.io_obs_bus_*` signals, and the data RAM's `TOP.SimTop.ram.read_1` registers. In this FST, `time_ps = 8244 + 2 * (cycle - 1)`.

| Marker | Cycle | Time (ps) | Observation |
|---|---:|---:|---|
| I_AR | 7626099 | 15260440 | Instruction AR VALID/READY are 1; address 800000f8. |
| I_R | 7626104 | 15260450 | Instruction R VALID/READY are 1; data 00412603. AR simultaneously accepts the next address, 800000fc. |
| D_AR | 7626107 | 15260456 | Data AR VALID/READY are 1; address 803fff74. |
| FRESH | 7626108 | 15260458 | fresh=1, io_data=00000002; kept still contains the previous word 00000075. |
| — | 7626109 | 15260460 | fresh=0; kept now contains 00000002. |
| D_R | 7626112 | 15260466 | Data R VALID/READY are 1, data=00000002, response=0; load PC800000f8 retires. |

Both reads respond five cycles after their AR transfer: the normal one cycle plus four added waits. For the data read, RVALID stays low in the four intervening cycles; the wait counter is 4, 3, 2, 1, then 0 in the response cycle.

This also explains Exercise 5.4. The synchronous RAM word is valid only in the fresh cycle. `Mux(fresh, io.data, kept)` uses it immediately and saves it for later response cycles. Here `io_data` returns to zero after the fresh cycle, while kept and the eventual R response retain 00000002. The current run demonstrates delayed RVALID, with RREADY high; it does not demonstrate receiver backpressure.
