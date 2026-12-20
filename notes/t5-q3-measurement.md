# T5.Q3 measurement: stores to a VGA palette entry

The prediction is preserved in `notes/t5-q3.md`, commit `1c3338d3f88462b00048921a1dd1a8eb1bc9e317`, which was pushed before the run. This is also the measured source revision. My assigned device is a VGA palette entry; I choose entry 1, address `0x20000044`, and compare it with RAM word `0x80001d38`. Both use the same 64-store function in `software/programs/busstore/main.c`, on `Forward`, `rv32im_zicsr`, `DIV_LATENCY=34`, `TICK_DIVISOR=1`, `SYNC_READ=1`, `RAM_WAIT=0`, with no mutant.

```bash
make -C 5-soc sim \
  VARIANT=Forward ARCH=rv32im_zicsr \
  DIV_LATENCY=34 TICK_DIVISOR=1 SYNC_READ=1 RAM_WAIT=0 MUTANT= \
  MAX_CYCLES=200000 \
  ELF=../build/t5-questions/sw/mycpu/rv32im_zicsr/busstore.elf \
  SIM_ARGS="+retire-log=../build/t5-q3/busstore.log +trace=../build/t5-q3/busstore.fst" \
  2>&1 | tee build/t5-q3/busstore-run.txt
```

The run exits with zero after 15771 cycles and 6341 instructions. Its fixed output matches the expected text:

```text
device stores=64
ram stores=64
device=63 ram=63
```

| Quantity | VGA palette | RAM |
|---|---:|---:|
| Stores | 64 | 64 |
| Predicted consecutive-store interval | 8 cycles | 7 cycles |
| Measured interval, all 63 intervals | 8 cycles | 7 cycles |
| Predicted first-to-last span | 504 cycles | 441 cycles |
| Measured first-to-last span | 504 cycles | 441 cycles |
| HPM region cycles | 535 | 471 |
| HPM region instret | 202 | 202 |
| HPM events 1 through 8 | 0,67,0,0,134,67,128,4 | 0,67,0,0,134,67,64,4 |
| Full-region cycles / 64 stores | 8.359375 | 7.359375 |

The steady interval prediction matches. Store PC `0x8000004c` retires at cycles 194 through 698 for the device, and 7463 through 7904 for RAM. The HPM regions include setup, calls, returns and counter-boundary work, so their averages are higher than the steady 8 and 7 cycles. The compiled function has two setup instructions, 192 loop instructions and a return; the region also contains seven instructions outside that function, giving 202. Each measured partition is exact. There are 67 taken branches or jumps including the surrounding calls and returns; the loop itself has 63 taken branches.

The full-region difference is exactly 64 cycles, all in event 7: two data-wait cycles per device store versus one per RAM store. The crossbar routes address 0x20000044 to the device shell, while instruction fetches use the RAM port. `MemPortSlave` buffers the device write, sends it to the VGA on the next cycle, and returns B one cycle later. The RAM returns B one cycle after accepting the write.

My screenshot uses the data master's `TOP.io_obs_bus_*` probes and the top-level retire signals. These are master-side READY values, not the shell's internal request signals. In this FST, `time_ps = 3756 + 2 * (cycle - 1)`.

| Cycle | Time (ps) | AWVALID / AWREADY | WVALID / WREADY | BVALID / BREADY | Observation |
|---|---:|---|---|---|---|
| C192 | 4138 | 1 / 1 | 1 / 1 | 0 / 1 | Address 20000044 and data 00000000 are accepted; WSTRB=f. |
| C193 | 4140 | 0 / 0 | 0 / 0 | 0 / 1 | The buffered device request is processed; the master is waiting for B. |
| C194 | 4142 | 0 / 0 | 0 / 0 | 1 / 1 | B response is OKAY (0); store PC8000004c retires. |
| C202 | 4158 | 0 / 0 | 0 / 0 | 1 / 1 | The next store retires, eight cycles after C194. |

This also explains Exercise 5.1 for the observed transaction: AW and W transfer only with their own VALID and READY both high, then B completes the write. Both are accepted in the same cycle here; this screenshot does not test different AW and W acceptance cycles. The independent wait registers in the master cover that other ordering.
