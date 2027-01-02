/* A second RISC-V, RV32IM, in plain C: what riscv.asm is held to. Written from the specification (riscv/riscv-isa-manual) and from nothing of the ROM's. tools/test_riscv.py
   holds it to a third one, Unicorn's.

   Memory is 64K. Whatever is above LIMIT is no memory for a program: a load or store there ends it with X_ADDRESS, as the ROM does. */
#include <stdint.h>

enum { X_NONE, X_ENV, X_ILLEGAL, X_ADDRESS, X_JUMP };
static struct { uint32_t x[32], pc; } V;
static uint8_t vmem[65536];
static unsigned vlimit, vcode0, vcode1;         /* memory ends here; the code is from here to here */
static unsigned vstore, vstored;                /* the last instruction's store: where, and how many bytes */

static uint32_t v_word(unsigned at) { return vmem[at] | vmem[at + 1] << 8 | vmem[at + 2] << 16 | (uint32_t)vmem[at + 3] << 24; }

static int v_step(void) {
    uint32_t w = v_word(V.pc & 0xFFFC), *x = V.x, next = V.pc + 4, r = 0;
    unsigned op = w & 127, rd = w >> 7 & 31, f = w >> 12 & 7, top = w >> 25;
    uint32_t a = x[w >> 15 & 31], b = x[w >> 20 & 31];
    int32_t i = (int32_t)w >> 20, sa = a, sb = b;
    int write = 1;
    vstored = 0;
    switch (op) {
    case 0x37: r = w & 0xFFFFF000; break;
    case 0x17: r = V.pc + (w & 0xFFFFF000); break;
    case 0x6F: r = next; next = V.pc + (((int32_t)w >> 31 << 20) | (w & 0xFF000) | (w >> 20 & 1) << 11 | (w >> 21 & 1023) << 1); break;
    case 0x67: if (f) return X_ILLEGAL; r = next; next = (a + i) & ~1u; break;
    case 0x63: {
        int take;
        switch (f) {
        case 0: take = a == b; break;   case 1: take = a != b; break;
        case 4: take = sa < sb; break;  case 5: take = sa >= sb; break;
        case 6: take = a < b; break;    case 7: take = a >= b; break;
        default: return X_ILLEGAL;
        }
        if (take) next = V.pc + (((int32_t)w >> 31 << 12) | (w >> 7 & 1) << 11 | (w >> 25 & 63) << 5 | (w >> 8 & 15) << 1);
        write = 0; break;
    }
    case 0x03: {
        uint32_t at = a + i, n = f & 3;
        if (f == 3 || f > 5) return X_ILLEGAL;
        if (at >= vlimit) return X_ADDRESS;
        for (unsigned k = 0; k < 1u << n; k++) r |= (uint32_t)vmem[(at + k) & 0xFFFF] << 8 * k;
        if (f == 0) r = (int8_t)r;
        if (f == 1) r = (int16_t)r;
        break;
    }
    case 0x23: {
        uint32_t at = a + (((int32_t)w >> 25 << 5) | rd);
        if (f > 2) return X_ILLEGAL;
        if (at >= vlimit) return X_ADDRESS;
        vstore = at; vstored = 1 << f;
        for (unsigned k = 0; k < 1u << f; k++) vmem[(at + k) & 0xFFFF] = b >> 8 * k;
        write = 0; break;
    }
    case 0x13: case 0x33: {
        if (op == 0x13) { b = sb = i; if (f == 1 || f == 5) { if (top & 0x5F || (f == 1 && top)) return X_ILLEGAL; } else top = 0; }
        else if (top == 1) {
            uint64_t uu = (uint64_t)a * b; int64_t ss = (int64_t)sa * sb, su = (int64_t)sa * (int64_t)(uint64_t)b;
            switch (f) {
            case 0: r = uu; break;
            case 1: r = ss >> 32; break;
            case 2: r = su >> 32; break;
            case 3: r = uu >> 32; break;
            case 4: r = !b ? ~0u : a == 0x80000000 && b == ~0u ? a : (uint32_t)(sa / sb); break;
            case 5: r = !b ? ~0u : a / b; break;
            case 6: r = !b ? a : a == 0x80000000 && b == ~0u ? 0 : (uint32_t)(sa % sb); break;
            case 7: r = !b ? a : a % b; break;
            }
            break;
        }
        else if (top & 0x5F || (top && f != 0 && f != 5)) return X_ILLEGAL;
        switch (f) {
        case 0: r = top ? a - b : a + b; break;
        case 1: r = a << (b & 31); break;
        case 2: r = sa < sb; break;
        case 3: r = a < b; break;
        case 4: r = a ^ b; break;
        case 5: r = top ? (uint32_t)(sa >> (b & 31)) : a >> (b & 31); break;
        case 6: r = a | b; break;
        case 7: r = a & b; break;
        }
        break;
    }
    case 0x0F: write = 0; break;                                                /* FENCE */
    case 0x73: return w == 0x73 ? X_ENV : X_ILLEGAL;                            /* ECALL. EBREAK, for a debugger that is not there, is none here */
    default: return X_ILLEGAL;
    }
    if (next != V.pc + 4 && (next & 3 || next < vcode0 || next >= vcode1)) return X_JUMP;
    if (write && rd) x[rd] = r;
    V.pc = next;
    return X_NONE;
}
