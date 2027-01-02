/* Where a program's pieces go in VMH11's memory. tools/rvcc.py gives this to the linker.

   Constants lie apart from code. The ROM rewrites the code when it loads a program (../load.asm), so what a program would read there is not what the compiler wrote. */
ENTRY(_start)
SECTIONS {
  . = 0x100;                                    /* what is below is nothing: address 0 is no address in C */
  .text : { KEEP(*(.start)) *(.text .text.*) . = ALIGN(16); _code_end = .; }
  .data : { *(.rodata .rodata.* .srodata .srodata.*) *(.data .data.* .sdata .sdata.*) . = ALIGN(4); _data_end = .; }
  .bss (NOLOAD) : { *(.bss .bss.* .sbss .sbss.* COMMON) . = ALIGN(8); _end = .; }     /* 0 at the start, and not in the file */
  /DISCARD/ : { *(.eh_frame*) *(.comment) *(.note*) *(.riscv.attributes) }
}
