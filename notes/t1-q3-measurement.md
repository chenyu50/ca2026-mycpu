# T1 Q3 Dhrystone measurements

I built Dhrystone separately with `LOOPS=700` and `LOOPS=1300`, using `PLATFORM=mycpu`, `ARCH=rv32i`, and `CONSOLE_UART=0`. Both runs used the default 4 MiB RAM and hardware from commit `5995392`. My prediction in `ea0bb46` was pushed before both runs.

| LOOPS | Predicted perf cycles | Measured perf cycles | Measured perf instret | perf cycles/loop | Whole-run cycles and instret |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 700 | About 340000 | 342383 | 342382 | 489 | 374667 each |
| 1300 | About 640000 | 635783 | 635782 | 489 | 668403 each |

Both runs printed `check: PASS` and `perf: DMIPS/MHz*1000 1163`. The 700-loop result was 2383 cycles above my rough prediction. The 1300-loop result was 4217 cycles below it.

I used only these two assigned runs to calculate the loop cost. If the measured cycles are `C(N) = A + B*N`, then:

    B = (635783 - 342383) / (1300 - 700)
      = 293400 / 600
      = 489 cycles per loop

    A = 342383 - 489*700
      = 83 cycles

    635783 - 489*1300 = 83 cycles

For these measurements, the model is therefore `C(N) = 489*N + 83`. The 83 cycles are fixed work inside the measured region. Program startup and report printing are outside this region and also contribute to the whole-run totals.

The program prints `cycles / LOOPS` using integer division. Since `C(N)/N = 489 + 83/N`, both assigned runs print 489 after the fractional part is discarded.

I used `build/t1-q3/loops700.log` to check the counter difference. This log contains 374667 instruction records and no idle lines. I counted cycles from zero using the instruction records. The mark lines do not add cycles.

On T1, `read_cycle()` and `read_instret()` use SimCtrl memory-mapped registers. The low halves are at `0x10001008` and `0x10001010`. Each helper reads high, low, then high again. The high-half reads were all zero in this run, with no retry.

| Sample | Cycle, starting from zero | MMIO address | Read value |
| --- | ---: | --- | ---: |
| Start CYCLE low | 11051 | `0x10001008` | 11051 |
| Start INSTRET low | 11091 | `0x10001010` | 11091 |
| End CYCLE low | 353434 | `0x10001008` | 353434 |
| End INSTRET low | 353473 | `0x10001010` | 353473 |

These are the four low-half load records from the log.

    pc=80000044 inst=00052503 next=80000048 rd=10 val=00002b2b mem=r:10001008:4:00002b2b csr=- trap=- halt=0 mip=-
    pc=80000044 inst=00052503 next=80000048 rd=10 val=00002b53 mem=r:10001010:4:00002b53 csr=- trap=- halt=0 mip=-
    pc=80000044 inst=00052503 next=80000048 rd=10 val=0005649a mem=r:10001008:4:0005649a csr=- trap=- halt=0 mip=-
    pc=80000044 inst=00052503 next=80000048 rd=10 val=000564c1 mem=r:10001010:4:000564c1 csr=- trap=- halt=0 mip=-

There are 39 records strictly between the starting CYCLE and INSTRET loads, so their cycle numbers differ by 40. At the end, there are 38 records strictly between the two loads, giving a difference of 39.

The measured differences are:

    perf cycles = 353434 - 11051 = 342383
    perf instret = 353473 - 11091 = 342382

    perf instret = perf cycles + 39 - 40
                 = perf cycles - 1

The compiled code explains the extra instruction at the start. Between the first pair of counter calls, PC `0x80000888` executes `lui s5,0x80003` to prepare a string address. Here, `s5` is saved register 5. The corresponding ending sequence has no such instruction. The 1300-loop build has the same counter-call sequence.

The reported perf counters therefore cover slightly different intervals. Their difference of one is consistent with every cycle producing an instruction record in the whole run.

I used these commands from the repository root.

    mkdir -p build/t1-q3
    make -C software dhrystone PLATFORM=mycpu ARCH=rv32i CONSOLE_UART=0 LOOPS=700 BUILD=../build/loops700
    make -C 1-single-cycle sim UART_DIVIDER=16 RAM_BYTES= ELF=../build/loops700/sw/mycpu/rv32i/dhrystone.elf SIM_ARGS="+retire-log=../build/t1-q3/loops700.log"
    make -C software dhrystone PLATFORM=mycpu ARCH=rv32i CONSOLE_UART=0 LOOPS=1300 BUILD=../build/loops1300
    make -C 1-single-cycle sim UART_DIVIDER=16 RAM_BYTES= ELF=../build/loops1300/sw/mycpu/rv32i/dhrystone.elf SIM_ARGS=""
