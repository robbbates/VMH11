/* setjmp writes down the registers that a function has to leave as they were: where it returns to, the stack pointer, and s0 to s11.
   longjmp puts them back. So it returns from setjmp a second time. */
#include <setjmp.h>

__attribute__((naked)) int setjmp(jmp_buf env) {
    __asm__("sw ra,0(a0)\n sw sp,4(a0)\n sw s0,8(a0)\n sw s1,12(a0)\n sw s2,16(a0)\n sw s3,20(a0)\n sw s4,24(a0)\n sw s5,28(a0)\n"
            "sw s6,32(a0)\n sw s7,36(a0)\n sw s8,40(a0)\n sw s9,44(a0)\n sw s10,48(a0)\n sw s11,52(a0)\n li a0,0\n ret");
}
__attribute__((naked)) void longjmp(jmp_buf env, int value) {
    __asm__("lw ra,0(a0)\n lw sp,4(a0)\n lw s0,8(a0)\n lw s1,12(a0)\n lw s2,16(a0)\n lw s3,20(a0)\n lw s4,24(a0)\n lw s5,28(a0)\n"
            "lw s6,32(a0)\n lw s7,36(a0)\n lw s8,40(a0)\n lw s9,44(a0)\n lw s10,48(a0)\n lw s11,52(a0)\n seqz a0,a1\n add a0,a0,a1\n ret");      /* (never 0: then it is 1) */
}
