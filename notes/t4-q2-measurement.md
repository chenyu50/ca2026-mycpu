# T4 Q2 Two producer measurement

I ran the same twoprod ELF on Stall, Forward and EarlyBranch after pushing prediction 917d147efaeb3e21661b732b7a2631865ebd654e. The source version was 8ff1d0555b621379d1d795cb23a9a12eacbfdd14. All runs used rv32im_zicsr, DIV_LATENCY=34, TICK_DIVISOR=1 and waits 0/0. Each run prints result=28 and exits 0.

The loop has 64 iterations and 320 retired instructions. Its address range is 0x8000006c through 0x8000007c. I define the measured loop interval as the first loop instruction's retirement through the last branch's retirement, both included. Cycle numbers below start at 1 and include the idle counts in the retire log.

| Variant | Loop cycles | Loop instructions | Loop CPI | Consumer stalls per iteration | Counter-branch stalls per iteration | Loop flush bubbles |
|---|---:|---:|---:|---:|---:|---:|
| Stall | 702 | 320 | 2.193750 | 2 | 2 | 126 |
| Forward | 446 | 320 | 1.393750 | 0 | 0 | 126 |
| EarlyBranch | 447 | 320 | 1.396875 | 0 | 1 | 63 |

The predicted loop stalls, 256/0/64, and flush bubbles, 126/126/63, match. There are 64 counter-branch dependencies but only 63 taken branches. The loop totals are 320+256+126=702, 320+0+126=446 and 320+64+63=447 cycles. EarlyBranch saves 63 flush bubbles against Forward but adds 64 counter-branch stalls, so its finite loop takes one more cycle.

| Variant | HPM cycles | HPM instructions | hpm2 | hpm4 | hpm5 | hpm8 | Whole-run cycles | Whole-run instructions |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Stall | 720 | 330 | 65 | 256 | 130 | 4 | 6917 | 3028 |
| Forward | 464 | 330 | 65 | 0 | 130 | 4 | 5655 | 2984 |
| EarlyBranch | 463 | 330 | 65 | 64 | 65 | 4 | 5328 | 2984 |

The HPM window includes ten instructions outside the loop, including the return from hpm_start and the call to bench_mark_stop. Those two redirects add four flush bubbles on Stall and Forward, or two on EarlyBranch. This explains hpm5=130/130/65 instead of the loop's 126/126/63. All six partition events add up exactly to HPM cycles minus HPM instructions.

The first Stall iteration retires the two producers at cycles 166 and 167, then the consumer at 170, the counter decrement at 171 and the branch at 174. Thus the retire log has idle 2 before the consumer and idle 2 before the branch. The next first producer retires at 177, after the two flush bubbles at 175 and 176.

The first Forward iteration retires at cycles 152, 153, 154, 155 and 156, with no data stall. Its next first producer retires at 159. EarlyBranch retires at 145, 146, 147, 148 and 150: its one data stall is before the branch, not before the assigned consumer. Its next first producer retires at 152.

The screenshot of the Stall waveform shows the two consumer stalls. With ID at consumer PC 0x80000074, decode_stall is 1 at cycles 166 and 167. At 166 the second producer is valid in EX and the first in MEM. At 167 EX is a bubble and the second producer is still valid in MEM. At 168 the consumer can issue; it is valid in EX at 169 and retires from MEM at 170. The corresponding retire idle cycles are 168 and 169, two stages after the ID stalls. Invalid EX/MEM slots can still display an old PC, so I check their valid bits too.

The FST time unit is ps. At the low-phase sampling points, cycle = (time_ps - 3708)/2 + 1. The two ID stalls are at 4038 and 4040 ps, release is at 4042 ps, and consumer retirement is at 4046 ps. Raw waveform: build/t4-q2/stall.fst. The original trace has not been changed.

I used these commands from the repository root:

```bash
mkdir -p build/t4-q2

make -C software twoprod csrloop \
  PLATFORM=mycpu ARCH=rv32im_zicsr CONSOLE_UART=0 \
  BUILD=../build/t4-questions

make -C 4-pipeline sim \
  VARIANT=Stall ARCH=rv32im_zicsr \
  DIV_LATENCY=34 TICK_DIVISOR=1 I_WAIT=0 D_WAIT=0 MUTANT= \
  MAX_CYCLES=1000000 \
  ELF=../build/t4-questions/sw/mycpu/rv32im_zicsr/twoprod.elf \
  SIM_ARGS="+retire-log=../build/t4-q2/stall.log +trace=../build/t4-q2/stall.fst" \
  2>&1 | tee build/t4-q2/stall-run.txt

make -C 4-pipeline sim \
  VARIANT=Forward ARCH=rv32im_zicsr \
  DIV_LATENCY=34 TICK_DIVISOR=1 I_WAIT=0 D_WAIT=0 MUTANT= \
  MAX_CYCLES=1000000 \
  ELF=../build/t4-questions/sw/mycpu/rv32im_zicsr/twoprod.elf \
  SIM_ARGS="+retire-log=../build/t4-q2/forward.log +trace=../build/t4-q2/forward.fst" \
  2>&1 | tee build/t4-q2/forward-run.txt

make -C 4-pipeline sim \
  VARIANT=EarlyBranch ARCH=rv32im_zicsr \
  DIV_LATENCY=34 TICK_DIVISOR=1 I_WAIT=0 D_WAIT=0 MUTANT= \
  MAX_CYCLES=1000000 \
  ELF=../build/t4-questions/sw/mycpu/rv32im_zicsr/twoprod.elf \
  SIM_ARGS="+retire-log=../build/t4-q2/earlybranch.log +trace=../build/t4-q2/earlybranch.fst" \
  2>&1 | tee build/t4-q2/earlybranch-run.txt
```
