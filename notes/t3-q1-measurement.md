# T3 Q1 Timer and interrupted division measurements

I ran `irqdiv` with `PERIOD=1777`, `DIV_LATENCY=34` and `TICK_DIVISOR=1`, after pushing the prediction in `e8e7677`. The measured source is in `ee97de3`, and the run stamp names HEAD `5b65836eafac`.

The run took **141264 cycles and 34550 retired instructions**, compared with my rough prediction of 140000 cycles. The difference is 1264 cycles. The checksum was `4e53b8c6`, and six of the eight timer interrupts landed in the checksum.

All cycle numbers below are one-based: each instruction or trap record adds one cycle, and `idle N` adds N. Harness `cycle_` is one less. The log has 34558 records, including eight trap records; `instret` excludes those traps.

The program does not write `mtime`. With tick divisor 1, its value at the start of cycle C is C - 1. I checked this against every logged low-half time read. For example, cycle 55 reads 54, cycle 1871 reads 1870, and cycle 3687 reads 3686. This gives the timer crossing independently of the interrupt record.

The following table includes the three interrupts used for the question, followed by the remaining interrupted attempts. Each timer is due in the same cycle as the interrupt record, so the first six have zero interrupt latency under this cycle convention.

| Interrupt | mtime = mtimecmp at start of IRQ cycle | IRQ cycle | Interrupted PC | Abandoned cycles | MRET cycle | Division retirement cycle |
|---|---:|---:|---|---:|---:|---:|
| 1 | 1831 | 1832 | `0x80000248` | 28 | 1900 | 1935 |
| 2 | 3647 | 3648 | `0x80000248` | 31 | 3716 | 3751 |
| 3 | 5463 | 5464 | `0x80000248` | 31 | 5532 | 5567 |
| 4 | 7279 | 7280 | `0x80000248` | 31 | 7348 | 7383 |
| 5 | 9095 | 9096 | `0x80000248` | 31 | 9164 | 9199 |
| 6 | 10911 | 10912 | `0x80000248` | 31 | 10971 | 11006 |

All six interrupts precede `divu a3,a3,a4` (`0x02e6d6b3`) at `0x80000248`. For the first interrupt, the division starts in cycle 1804. It has no record for cycles 1804 through 1831, then the interrupt is recorded in cycle 1832. Those 28 cycles are lost. The handler returns in cycle 1900. The division starts again in cycle 1901 and retires in cycle 1935: 34 waiting cycles plus its retirement cycle, or 35 cycles in total. It uses the same numerator and divisor after the return.

The first interrupt and its preceding work are in these unmodified log lines:

```text
pc=80000234 inst=00559593 next=80000238 rd=11 val=3df28e60 mem=- csr=- trap=- halt=0 mip=-
pc=80000238 inst=00d585b3 next=8000023c rd=11 val=3df28e6c mem=- csr=- trap=- halt=0 mip=-
pc=8000023c inst=00170713 next=80000240 rd=14 val=00000028 mem=- csr=- trap=- halt=0 mip=-
pc=80000240 inst=010787b3 next=80000244 rd=15 val=5bb7b851 mem=- csr=- trap=- halt=0 mip=-
pc=80000244 inst=0097d693 next=80000248 rd=13 val=002ddbdc mem=- csr=- trap=- halt=0 mip=-
idle 28
pc=80000248 inst=00000000 next=80000044 rd=0 val=00000000 mem=- csr=- trap=80000007:00000000 halt=0 mip=00000080
```

The matching return and restarted division are:

```text
pc=800000d0 inst=30200073 next=80000248 rd=0 val=00000000 mem=- csr=- trap=- halt=0 mip=-
idle 34
pc=80000248 inst=02e6d6b3 next=8000024c rd=13 val=0001257f mem=- csr=- trap=- halt=0 mip=-
```

The next two selected interrupts are:

```text
pc=80000244 inst=0097d693 next=80000248 rd=13 val=004a36e2 mem=- csr=- trap=- halt=0 mip=-
idle 31
pc=80000248 inst=00000000 next=80000044 rd=0 val=00000000 mem=- csr=- trap=80000007:00000000 halt=0 mip=00000080
```

```text
pc=80000244 inst=0097d693 next=80000248 rd=13 val=0023b520 mem=- csr=- trap=- halt=0 mip=-
idle 31
pc=80000248 inst=00000000 next=80000044 rd=0 val=00000000 mem=- csr=- trap=80000007:00000000 halt=0 mip=00000080
```

The two WFI waits are separate from the six abandoned divisions:

| WFI | First attempted cycle | Retirement cycle | Waiting cycles |
|---|---:|---:|---:|
| 1 | 134177 | 135938 | 1761 |
| 2 | 136011 | 137753 | 1742 |

The first WFI wakes in cycle 135938, when `mtime` reaches 135937. Global MIE is still clear, so WFI retires first. The next instruction enables MIE in cycle 135939, then the interrupt precedes the following instruction in cycle 135940. The WFI record keeps the pre-wait `mip`, while the next records show MTIP pending.

```text
idle 1761
pc=800002e0 inst=10500073 next=800002e4 rd=0 val=00000000 mem=- csr=- trap=- halt=0 mip=-
pc=800002e4 inst=30062073 next=800002e8 rd=0 val=00000000 mem=- csr=300:00001888 trap=- halt=0 mip=00000080
pc=800002e8 inst=00000000 next=80000044 rd=0 val=00000000 mem=- csr=- trap=80000007:00000000 halt=0 mip=00000080
```

The complete waiting-cycle account is:

| Reason | Cycles |
|---|---:|
| 3000 completed checksum divisions, 34 waits each | 102000 |
| 30 completed divisions in the output code, 34 waits each | 1020 |
| Six abandoned division attempts: 28 + 5 × 31 | 183 |
| Two WFI waits: 1761 + 1742 | 3503 |
| Eight trap cycles | 8 |
| Total | 106714 |

This equals `141264 - 34550`. Handler instructions retire normally and are already included in `instret`. I count a trap cycle separately from the abandoned attempt. The existing log checker also accepted the full log against the golden model, including all eight interrupts.

I used this command from the repository root:

```bash
make -C 3-csr-trap sim ARCH=rv32im_zicsr DIV_LATENCY=34 TICK_DIVISOR=1 MUTANT= MAX_CYCLES=1000000 ELF=../build/t3-questions/sw/mycpu/rv32im_zicsr/irqdiv.elf SIM_ARGS="+retire-log=../build/t3-q1/irqdiv.log +trace=../build/t3-q1/irqdiv.fst"
```
