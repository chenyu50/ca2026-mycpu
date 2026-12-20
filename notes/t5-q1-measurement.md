# T5.Q1 measurement: the price of the bus

The prediction is preserved in `notes/t5-q1.md`, commit `c646571e0bbd9a81bfe083f11163b10f89a3897d`, which was pushed before the run. The measured source revision is `1c3338d3f88462b00048921a1dd1a8eb1bc9e317`. I use the assigned `qrcode-table-L` and `EarlyBranch`, with `Forward` as the second variant: `rv32im_zicsr`, `DIV_LATENCY=34`, `TICK_DIVISOR=1`, `SYNC_READ=1`, `RAM_WAIT=0`, and no mutant.

```bash
make -C 5-soc bench \
  ARCH=rv32im_zicsr DIV_LATENCY=34 TICK_DIVISOR=1 \
  SYNC_READ=1 RAM_WAIT=0 MUTANT= \
  2>&1 | tee build/t5-q1/bench.log
```

The complete report is `build/bench/t5.csv` (60 rows). Both selected runs exit with zero. The comparison below uses the HPM interval, as the prediction did.

| HPM quantity | EarlyBranch predicted | EarlyBranch measured | Forward predicted | Forward measured |
|---|---:|---:|---:|---:|
| instret | 630138 | 630138 | 630138 | 630138 |
| event 1 | 92174 | 92174 | 92174 | 92174 |
| event 2 | 83410 | 83410 | 83410 | 83410 |
| event 3 | 0 | 0 | 0 | 0 |
| event 4 | 106436 | 106436 | 43334 | 43334 |
| event 5 | 83410 | 75559 | 166820 | 166820 |
| event 6 | 83410 | 83410 | 83410 | 83410 |
| event 7 | 130082 | 130082 | 130082 | 130082 |
| event 8 | 35 | 34 | 34 | 34 |
| cycles | 1125685 | 1117833 | 1145992 | 1145992 |

The added waits match both variants: event 6 is 83410, and event 7 is `96262 loads + 33820 stores = 130082`. All Forward predictions match. EarlyBranch is 7852 cycles below my estimate: 7851 fewer flush bubbles and one fewer Other cycle. Every other event is unchanged, and both measured partitions add up exactly. Events 2 and 3 are occurrence counts, outside the partition sum.

My estimate kept the T4 flush count unchanged. In EarlyBranch, a branch can redirect from ID while EX is empty and an older memory access is still waiting in MEM. A following flush gap can overlap that wait. Counting the T4 L-region instruction stream gives 7292 taken branches or jumps immediately after a store, plus 559 immediately after a load whose destination they do not use: 7851 cases, matching the measured flush reduction. This is a source-and-trace explanation; I did not capture a T5 EarlyBranch waveform for each case.

The one-cycle Other difference is at the start of the measured region. The counter-release instruction at PC80002d40 retires at T4 C7852 and T5 C10890. The following return at PC80002d44 goes to the first `cycleh` read at PC800000d8 (instruction c8002cf3).

On T4, that CSR is already in ID when the return commits at C7855. Because MEM still holds the return in that cycle, `serial_wait=1`, and ID emits an Other bubble. It reaches MEM at C7857 and raises event 8. On T5, the target instruction has not arrived when the return commits at C10893: ID is empty and `fetch.io_gap=6`, so ID emits an instruction-wait bubble instead. It reaches MEM at C10895 and raises event 6. The added fetch delay replaces the serialization bubble that was already present on T4.

| Position after counter release | T4 | T5 |
|---|---|---|
| +3 cycles | C7855: return retires; target CSR is in ID, blocked by serial_wait. | C10893: return retires; ID is empty, waiting for the target fetch. |
| +4 cycles | C7856: target CSR issues; MEM counts a flush bubble. | C10894: target CSR issues; MEM counts a flush bubble. |
| +5 cycles | C7857: MEM counts Other; its counter changes from 2 to 3 at the next edge. | C10895: MEM counts I-side wait; its counter changes from 0 to 1, while Other stays 2. |
| +6 cycles | C7858: target CSR retires. | C10896: target CSR retires. |

Both first CSR reads retire six cycles after counter release. Charging an extra I-side wait for this return while retaining T4's Other bubble therefore double-counts one cycle. In the FST files, C7857 is 23956 ps and C10895 is 30032 ps (`time_ps = 8244 + 2 * (cycle - 1)`).

The boundary captures account for all Other cycles:

| Counter observation | T4 | T5 |
|---|---:|---:|
| Other after the opening CSR reads | 17 | 16 |
| Other at the beginning of the ending capture | 17 | 16 |
| Additional Other pulses in the ending capture | 18 | 18 |
| Other when counters freeze | 35 | 34 |

The diagnostic runs keep the same build parameters and ELF. The two head captures use MAX_CYCLES=50000 and trace-start=0, with a retire log. The tail captures use the following limits; each intentionally ends with a timeout rather than running the whole program again.

| Task | Capture | MAX_CYCLES | trace-start | File under build/t5-q1/other-boundaries/ |
|---|---|---:|---:|---|
| 4-pipeline | Opening | 50000 | 0 | t4-head.fst |
| 5-soc | Opening | 50000 | 0 | t5-head.fst |
| 4-pipeline | Ending | 920069 | 919917 | t4-tail.fst |
| 5-soc | Ending | 1128747 | 1128595 | t5-tail.fst |

For T4, I_WAIT=0 and D_WAIT=0; for T5, SYNC_READ=1 and RAM_WAIT=0. In both, VARIANT=EarlyBranch. The captured head retirements match the logs record by record: 40985 records on T4 and 30961 on T5. The tail counters freeze at C920045 and C1128723, reproducing the original HPM intervals of 912193 and 1117833 cycles.

The shorter printed benchmark interval reports EarlyBranch `1117811 cycles / 630122 instructions`, CPI `1.774`, and Forward `1145968 / 630122`, CPI `1.819`. These are separate CSV columns, not the HPM quantities compared above.
