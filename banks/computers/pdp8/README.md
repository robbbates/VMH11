# ROM bank 13: a PDP-8, for OS/8

`pdp8.asm` makes the machine a PDP-8 with 32K words of 12 bits, extended arithmetic, a terminal and two RK05 disk drives on the SD card. It runs **OS/8**, DEC's system, which is here:
[`software/`](software/README.md). [`docs/pdp8.md`](../../../docs/pdp8.md) says how to use it and how it works.

| | |
|---|---|
| `pdp8.asm` | The ROM's source, `pdp8.bin` its bytes, `pdp8.lst` the listing |
| [`software/`](software/README.md) | `os8.rk05.gz`, the disk, with DEC's licence |
| `programs/` | Ours, on that disk: `hello.ba`, `hello.ft` and `hello.pa`, the same small thing in BASIC, FORTRAN and PAL8. `init.cm` and `init.tx`: what OS/8 says when it starts |
| `ext/` | Not in git: put the PiDP-8/I project's `ock.rk05` here, and `python3 tools/test_pdp8.py` plays its games too |
