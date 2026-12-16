# T1 Q2 Smaller RAM measurement

I ran both versions of `quicksort` with `RAM_BYTES=131072`. My prediction in `ac7bf59` was committed and pushed before the first run. Both runs used the hardware from commit `5076e25`.

| ELF layout | Cycles | Reported instret | Harness exit code | make exit code |
| --- | ---: | ---: | ---: | ---: |
| Original 4 MiB linker layout | 820 | 819 | 69 | 2 |
| New 128 KiB linker layout | 31237 | 31237 | 0 | 0 |

The original run printed this final harness message.

    sim: halted: cause=5 (bad-address) pc=0x80000194 cycles=820 instret=819

This agrees with my prediction. The original linker script puts `__stack_top` at `0x80400000`, even though the smaller model only has RAM from `0x80000000` to `0x8001ffff`.

The last instruction record is `00912a23` at PC `0x80000194`, which is `sw s1,20(sp)`. Here, `s1` is saved register 1 and `sp` is the stack pointer. The preceding instruction subtracts 32 from the stack pointer, leaving `0x803fffe0`. The store address is therefore `0x803fffe0 + 0x14 = 0x803ffff4`.

The end of the original log shows this sequence.

    pc=80000190 inst=fe010113 next=80000194 rd=2 val=803fffe0 mem=- csr=- trap=- halt=0 mip=-
    pc=80000194 inst=00912a23 next=80000194 rd=0 val=00000000 mem=- csr=- trap=- halt=5 mip=-
    idle 1
    end cycles=820 instret=819 halt=5

No DataBus region contains `0x803ffff4`. The unmapped-address path immediately returns a valid response with its error bit set. MemoryAccess reports a fault, and the memory-stage check in `CPU.haltCause` selects `BadAddress`, which has value 5. The CPU stops without committing the store.

The halt record has `mem=-` because it reports no completed memory write. The address still comes from decoding the store and using the preceding stack pointer value. The unchanged next PC also shows that execution does not continue past the instruction.

In `sim/main.cpp`, the harness returns `64 + halt_cause`, giving `64 + 5 = 69`. The outer make command returns 2 after its simulation recipe fails.

For the smallest change outside the RTL, I copied `software/runtime/link.ld` and changed its RAM length from `4M` to `128K`. I used the copy only for a separate software build in `build/t1-q2/fixed`.

The new map gives `__stack_top = 0x80020000` and `__heap_end = 0x80010000`. After the 32-byte stack allocation, the first store uses `0x8001fff4`, which is inside the smaller RAM.

The fixed log records the completed store and normal program exit.

    pc=80000194 inst=00912a23 next=80000198 rd=0 val=00000000 mem=w:8001fff4:4:00000000 csr=- trap=- halt=0 mip=-
    end cycles=31237 instret=31237 exit=0

I counted cycles from the beginning of each log, starting at zero. Each instruction record takes one cycle, and an `idle N` line accounts for N cycles.

| Cycle | Original ELF | Fixed ELF |
| ---: | --- | --- |
| 817 | PC `0x80000190` sets the stack pointer to `0x803fffe0` | The same PC sets it to `0x8001ffe0` |
| 818 | The store at `0x80000194` reports halt 5, no memory write, and an unchanged next PC | The store writes four bytes at `0x8001fff4` and continues to `0x80000198` |
| 819 | One idle cycle after the halt record | Execution continues at `0x80000198` |

These records help explain Exercise 1.9, which selects the halt cause, and Exercise 1.10, which reports the instruction effects. They also show the PC behavior required by Exercise 1.1.

The original log contains 819 instruction records, including the halt record, followed by one idle cycle. The harness counts non-trap records in `instret`, including this halt record. This does not mean the failed store committed.

The fixed output matches `software/programs/quicksort/expected.txt`.

    n=200 min=-8376441 max=8366059
    sorted=1 checksum=0xbbb77bac

I used these commands from the repository root. The first simulation is expected to return a nonzero status.

    mkdir -p build/t1-q2
    make -C 1-single-cycle sim RAM_BYTES=131072 ELF=../build/sw/mycpu/rv32i/quicksort.elf SIM_ARGS="+retire-log=../build/t1-q2/original.log"
    sed 's/LENGTH = 4M/LENGTH = 128K/' software/runtime/link.ld > build/t1-q2/link-128k.ld
    make -C software quicksort PLATFORM=mycpu ARCH=rv32i BUILD=../build/t1-q2/fixed LDFLAGS="-march=rv32i -mabi=ilp32 -nostdlib -static -T ../build/t1-q2/link-128k.ld -Wl,--no-warn-rwx-segments"
    make -C 1-single-cycle sim RAM_BYTES=131072 ELF=../build/t1-q2/fixed/sw/mycpu/rv32i/quicksort.elf SIM_ARGS="+retire-log=../build/t1-q2/fixed.log"
