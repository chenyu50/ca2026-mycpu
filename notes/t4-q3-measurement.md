# T4 Q3 Counter serialization measurement

I ran csrloop after pushing prediction 8ff1d0555b621379d1d795cb23a9a12eacbfdd14. This was also the source version for all three runs. The counter is mcycle, with rv32im_zicsr, DIV_LATENCY=34, TICK_DIVISOR=1 and waits 0/0. Each run prints counter loop completed and exits 0.

The loop has 64 iterations and 256 instructions, at PCs 0x80000068 through 0x80000074. I measure its interval from the first csrr's retirement through the last branch's retirement, both included.

| Variant | Predicted steady CPI | Measured steady iteration cycles | Finite loop cycles | Loop instructions | Finite loop CPI |
|---|---:|---:|---:|---:|---:|
| Stall | 2.5 | 10 | 638 | 256 | 2.492188 |
| Forward | 2.0 | 8 | 510 | 256 | 1.992188 |
| EarlyBranch | 2.25 | 9 | 574 | 256 | 2.242188 |

Every one of the 63 intervals between consecutive csrr retirements is 10/8/9 cycles, matching the prediction. The finite loop CPI is slightly lower because it ends at the last branch and has no final taken-branch restart.

| Variant | HPM cycles | HPM instructions | hpm2 | hpm4 | hpm5 | hpm8 | Whole-run cycles | Whole-run instructions |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Stall | 661 | 267 | 65 | 130 | 130 | 134 | 8663 | 3790 |
| Forward | 531 | 267 | 65 | 0 | 130 | 134 | 7280 | 3746 |
| EarlyBranch | 593 | 267 | 65 | 64 | 65 | 197 | 6880 | 3746 |

The HPM window includes eleven extra instructions, so its CPI is separate from the loop CPI. The setup and helper code also add stalls or bubbles. For example, Stall has two extra data stalls in the result-copy sequence after the loop, giving hpm4=130 rather than the loop branch's 128. All three HPM partition identities hold exactly.

Every csrr blocks younger issue while it is in EX and MEM, giving 64*2=128 other cycles. With the six setup and counter-boundary cycles, Stall and Forward have hpm8=134. EarlyBranch adds one other cycle at each of the 63 loop restarts: the target csrr arrives in ID while the previous branch is still in MEM. Its hpm8 is therefore 128+63+6=197.

On Stall, the first csrr retires at cycle 167. Cycles 168 and 169 have no retire record; the dependent add retires at 170, the decrement at 171 and the branch at 174. The next csrr retires at 177. Forward's corresponding cycles are 153, 156, 157, 158 and 161. EarlyBranch's are 146, 149, 150, 152 and 155.

The dependent add uses the value in argument register a1 after the CSR commits. The source requires every younger instruction to wait, including an independent one. These cycles are charged to other because behind_serial is set; they are not a load-use stall caused by waiting for RAM data. The loop-counter branch has its own data hazard, counted separately in hpm4.

I used these commands from the repository root:

```bash
mkdir -p build/t4-q3

make -C software twoprod csrloop \
  PLATFORM=mycpu ARCH=rv32im_zicsr CONSOLE_UART=0 \
  BUILD=../build/t4-questions

make -C 4-pipeline sim \
  VARIANT=Stall ARCH=rv32im_zicsr \
  DIV_LATENCY=34 TICK_DIVISOR=1 I_WAIT=0 D_WAIT=0 MUTANT= \
  MAX_CYCLES=1000000 \
  ELF=../build/t4-questions/sw/mycpu/rv32im_zicsr/csrloop.elf \
  SIM_ARGS="+retire-log=../build/t4-q3/stall.log" \
  2>&1 | tee build/t4-q3/stall-run.txt

make -C 4-pipeline sim \
  VARIANT=Forward ARCH=rv32im_zicsr \
  DIV_LATENCY=34 TICK_DIVISOR=1 I_WAIT=0 D_WAIT=0 MUTANT= \
  MAX_CYCLES=1000000 \
  ELF=../build/t4-questions/sw/mycpu/rv32im_zicsr/csrloop.elf \
  SIM_ARGS="+retire-log=../build/t4-q3/forward.log" \
  2>&1 | tee build/t4-q3/forward-run.txt

make -C 4-pipeline sim \
  VARIANT=EarlyBranch ARCH=rv32im_zicsr \
  DIV_LATENCY=34 TICK_DIVISOR=1 I_WAIT=0 D_WAIT=0 MUTANT= \
  MAX_CYCLES=1000000 \
  ELF=../build/t4-questions/sw/mycpu/rv32im_zicsr/csrloop.elf \
  SIM_ARGS="+retire-log=../build/t4-q3/earlybranch.log" \
  2>&1 | tee build/t4-q3/earlybranch-run.txt
```
