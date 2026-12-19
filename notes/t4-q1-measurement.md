# T4 Q1 Wait state measurement

I ran Stall with I_WAIT=1 and D_WAIT=3 after pushing prediction 3da759e3fd9dfbcd3e194d375caeca79a8f90559. The run printed PREDICT T4.Q1 at 3da759e3fd, pushed. The source version was 8ff1d0555b621379d1d795cb23a9a12eacbfdd14. The build was rv32im_zicsr, DIV_LATENCY=34, TICK_DIVISOR=1 and the default 500 Dhrystone loops.

| Counter | Waits 0/0 | Waits 1/3 | Change |
|---|---:|---:|---:|
| Program cycles | 449539 | 781051 | +331512 |
| Program instructions | 243020 | 243020 | +0 |
| HPM cycles | 449587 | 781105 | +331518 |
| HPM instructions | 243041 | 243041 | +0 |
| hpm1 | 0 | 0 | +0 |
| hpm2 | 43509 | 43509 | +0 |
| hpm3 | 0 | 0 | +0 |
| hpm4 | 119500 | 118000 | -1500 |
| hpm5 | 87018 | 87018 | +0 |
| hpm6 | 0 | 43509 | +43509 |
| hpm7 | 0 | 289509 | +289509 |
| hpm8 | 28 | 28 | +0 |

The program CPI changed from 1.850 to 3.214. The score changed from 633 to 364 DMIPS/MHz*1000. The complete run took 869295 cycles and retired 273369 instructions; these whole-run counts include the reporting code and are a separate interval.

The predicted data waits were 96503 * 3 = 289509, and the measured hpm7 is exactly 289509. The predicted instruction waits were about 43509, and hpm6 is exactly 43509, matching one extra wait for each of the 43509 redirects. The loop has no divider waits or traps.

The simple estimate was 782605 HPM cycles. The measurement is 781105, lower by 1500. The event table accounts for the difference: hpm4 fell from 119500 to 118000, while the other baseline events stayed the same. Wait states change pipeline backpressure and the arrival of younger instructions, so the cycles separately exposed as data hazards need not stay unchanged. This run did not record a per-access trace identifying each of those 1500 cycles.

The exact difference is 43509 + 289509 - 1500 = 331518 HPM cycles. The HPM identity is 781105 - 243041 = 118000 + 87018 + 43509 + 289509 + 28 = 538064.

For a request accepted at t, the response arrives at t+w, the registered queue can supply ID at t+w+1, and the credit becomes visible at t+w+2. The minimum fetch credit depth is therefore w+2 for a port accepting one request per cycle. I_WAIT=1 needs 3 entries, so fetchDepth=4 is enough for straight-line code. Here hpm6 equals hpm2; the observed waits fit the redirect cost rather than a recurring straight-line shortage.

I used this command from the repository root:

    make -C 4-pipeline bench-one VARIANT=Stall ARCH=rv32im_zicsr CONSOLE_UART=0 DIV_LATENCY=34 TICK_DIVISOR=1 I_WAIT=1 D_WAIT=3 MUTANT= BENCH_OUT=../build/t4-q1.csv

The complete output is build/t4-q1/waits-bench.log and the report is build/t4-q1.csv. All ten CSV rows exit 0 and satisfy the HPM partition identity. The baseline report remains build/bench/t4.csv.
