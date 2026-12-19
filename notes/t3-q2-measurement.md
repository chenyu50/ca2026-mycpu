# T3 Q2 Tick divisor measurements

I ran the original `irqtrap` and `perf` ELFs with tick divisors 1 and 14, using divider latency 34. The prediction was pushed in `16ae590`, before the tick-14 runs. Both sets use source HEAD `5b65836eafac`.

| Program | Tick divisor | Cycles | Retired instructions |
|---|---:|---:|---:|
| irqtrap | 1 | 35528 | 31550 |
| irqtrap | 14 | 172171 | 129213 |
| perf | 1 | 17028 | 12846 |
| perf | 14 | 17028 | 12846 |

My rough prediction for `irqtrap` was 180000 cycles. The measurement was 7829 cycles lower. The checksum stayed `88080046`; the final tick count, two extra WFI wake-ups, disabled `mie`, pending MTIP and zero bad causes also stayed the same. The timing line changed from `perf: 6 of 8 ticks landed in the checksum` to `perf: 1 of 8 ticks landed in the checksum`. Its final cycle and instruction counts changed as shown above.

The complete program output and counts of `perf` were identical. Its measured region had `mcycle=3552`, `minstret=1410`, event 1 = 2142 and event 2 = 128. Events 3 through 8 were zero. It does not enable timer interrupts or wait in WFI, so changing the CLINT tick rate does not change this work.

The following cycle numbers are one-based, reconstructed by counting every record and the `idle` spans. A WFI's waiting cycles exclude its retirement cycle.

| Tick divisor | WFI | First attempted cycle | Retirement cycle | Waiting cycles |
|---|---:|---:|---:|---:|
| 1 | 1 | 28993 | 30478 | 1485 |
| 1 | 2 | 30551 | 32016 | 1465 |
| 14 | 1 | 126656 | 147631 | 20975 |
| 14 | 2 | 147704 | 168659 | 20955 |

At tick divisor 1, the first WFI's compare value is 30477, so it wakes in cycle 30478. At divisor 14, the value is 10545, so it wakes in cycle `14 × 10545 + 1 = 147631`. The corresponding second compare values are 32015 and 12047, giving wake cycles 32016 and 168659. The logged time reads agree with `mtime = floor((C - 1) / TICK_DIVISOR)` throughout both runs. The time between setting the compare value and reaching WFI, along with the tick phase, matters to the exact wait.

The first six interrupts occur during the checksum with divisor 1. With divisor 14, only the first does; the other five arrive while the program polls `ticks`. That polling executes instructions. It explains why the instruction count also rises, while the extra WFI waits add cycles without retiring instructions.

| Waiting-cycle account | Tick 1 | Tick 14 |
|---|---:|---:|
| 30 completed divisions × 34 | 1020 | 1020 |
| Two WFI waits | 2950 | 41930 |
| Eight trap cycles | 8 | 8 |
| cycles - instret | 3978 | 42958 |

The total cycle increase is `172171 - 35528 = 136643`. It splits into `129213 - 31550 = 97663` more retired instructions and `41930 - 2950 = 38980` more WFI waiting cycles. The division waits and trap count are unchanged.

The tick-14 `cosim-programs` run passed all 16 programs in its fixed list. The replay advances cycles using the log, checks modeled device state and uses the recorded `mip` to decide interrupts in the golden model. The slower timer therefore changes the schedule consistently on both sides. These are the printed results:

```text
PREDICT T3.Q2: notes/t3-q2.md at 16ae59002c, pushed
  RUN      quicksort (+retire-log)
  RUN      sb (+retire-log)
  RUN      strings (+retire-log)
  RUN      muldiv (+retire-log)
  RUN      qrcode (+retire-log)
  RUN      dhrystone (+retire-log)
  RUN      duremark (+retire-log)
  RUN      ecall (+retire-log)
  RUN      perf (+retire-log)
  RUN      irqtrap (+retire-log)
  RUN      quiz-arith (+retire-log)
  RUN      quiz-sine (+retire-log)
  RUN      quiz-nn (+retire-log)
  RUN      quiz-enc (+retire-log)
[info] PASS quicksort: 25609 records in 26153 cycles (544 without a record) agree with the golden model, exit 0
[info] PASS sb: 10040 records in 14664 cycles (4624 without a record) agree with the golden model, exit 0
[info] PASS strings: 8573 records in 13605 cycles (5032 without a record) agree with the golden model, exit 0
[info] PASS muldiv: 92357 records in 176923 cycles (84566 without a record) agree with the golden model, exit 0
[info] PASS qrcode: 3215286 records in 3722192 cycles (506906 without a record) agree with the golden model, exit 0
[info] PASS dhrystone: 272951 records in 276147 cycles (3196 without a record) agree with the golden model, exit 0
[info] PASS duremark: 940863 records in 945691 cycles (4828 without a record) agree with the golden model, exit 0
[info] PASS ecall: 4753 records in 4889 cycles (136 without a record) agree with the golden model, exit 0
[info] PASS perf: 12846 records in 17028 cycles (4182 without a record) agree with the golden model, exit 0
[info] PASS irqtrap: 129221 records in 172171 cycles (42950 without a record) agree with the golden model, exit 0
[info] PASS quiz-arith: 3818777 records in 4099073 cycles (280296 without a record) agree with the golden model, exit 0
[info] PASS quiz-sine: 5117279 records in 5120407 cycles (3128 without a record) agree with the golden model, exit 0
[info] PASS quiz-nn: 4226835 records in 4234859 cycles (8024 without a record) agree with the golden model, exit 0
[info] PASS quiz-enc: 4419031 records in 4422771 cycles (3740 without a record) agree with the golden model, exit 0
  RUN      fibonacci (+retire-log)
  RUN      jit (+retire-log)
[info] PASS fibonacci: 2552643 records in 2552643 cycles (0 without a record) agree with the golden model, exit 0
[info] PASS jit: 795 records in 795 cycles (0 without a record) agree with the golden model, exit 42
```

I ran both tick values from the repository root:

```bash
for t3_tick in 1 14; do
  for t3_program in irqtrap perf; do
    make -C 3-csr-trap sim ARCH=rv32im_zicsr DIV_LATENCY=34 TICK_DIVISOR="$t3_tick" MUTANT= MAX_CYCLES=1000000 ELF="../build/sw/mycpu/rv32im_zicsr/$t3_program.elf" SIM_ARGS="+retire-log=../build/t3-q2/tick$t3_tick-$t3_program.log"
  done
done
make -C 3-csr-trap cosim-programs ARCH=rv32im_zicsr DIV_LATENCY=34 TICK_DIVISOR=14 MUTANT=
```
