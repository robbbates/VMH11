/* PDP-8 programs made up at random, for tools/pdp8_bench.c (the ROM against pdp8_ref.h) and tools/pdp8_simh.c (pdp8_ref.h
   against SIMH). Both get the same ones for the same seed.

   Each test: registers made up, and a few words of code at an address made up, often the last word of a page or of a field, and
   often in field 7, which the ROM keeps in another way than the others. From there up to MADE_LONG instructions are done, wherever
   they lead: all of memory is made up too, so there is always something to do. What they store is stored, code or not. */
enum { MADE_LONG = 8 };
static uint64_t made_seed = 88172645463325252ULL;
static unsigned rnd(void) { made_seed ^= made_seed << 13; made_seed ^= made_seed >> 7; made_seed ^= made_seed << 17; return made_seed >> 20 & 0xFFFFFF; }

static unsigned awkward(void) {                         /* a number that is hard on the carry, or any */
    static const unsigned v[] = { 0, 0, 1, 2, 0177, 0200, 0377, 0400, 03777, 04000, 04001, 06000, 07400, 07600, 07776, 07777 };
    return rnd() & 1 ? v[rnd() % 16] : rnd() & 07777;
}
static unsigned made_word(void) {                       /* an instruction */
    unsigned w = rnd() & 07777;
    switch (rnd() % 16) {
    case 0: return 06201 | (w & 070) | (rnd() % 3 + 1);                     /* CDF, CIF or both */
    case 1: return 06204 | (w & 070);                                       /* RDF to RMF */
    case 2: return 07401 | (w & 0376);                                      /* the extended arithmetic */
    case 3: return w & 05777 & ~0370;                                       /* page 0, and often the words that count by themselves */
    case 4: return 0400 | (w & 07017);
    case 5: return 04400 | (w & 01377);                                     /* JMS and JMP by a pointer */
    case 6: return 07000 | (w & 0777);
    case 7: return 06000 | (w & 7);                                         /* ION and its like */
    }
    return w;
}
/* Is this one that a test should not do? HLT, and the devices, for which there are tests of their own */
static int not_made(unsigned ir) {
    if (ir >> 9 == 6) { unsigned d = ir >> 3 & 077; return d == 3 || d == 4 || d == 074; }
    return (ir & 07403) == 07402;
}
/* poke stores a word in every memory that there is. How many words were made from R.pc on: the return value */
static int make_test(void (*poke)(unsigned at, unsigned v)) {
    unsigned at, n = 5;
    R.ac = awkward(); R.l = rnd() & 1; R.mq = awkward(); R.sc = rnd() & 037; R.gtf = rnd() & 1; R.sf = rnd() & 077;
    R.ifld = rnd() % 4 ? rnd() & 7 : 7; R.dfld = rnd() % 4 ? rnd() & 7 : 7; R.ib = R.ifld;
    R.ion = rnd() % 4 == 0; R.delay = R.inhibit = 0;
    at = rnd() & 07777;
    if (rnd() & 1) at |= 0174;                                              /* the end of a page, */
    if (rnd() % 8 == 0) at &= 0177;                                         /*   page 0, */
    if (rnd() % 16 == 0) at |= 07600;                                       /*   and the last page */
    R.pc = at;
    for (unsigned i = 0; i < n; i++) poke(R.ifld << 12 | ((at + i) & 07777), made_word());
    for (unsigned i = 0; i < 3; i++) {                                      /* some words that are read soon */
        unsigned p = rnd() & 1 ? 010 + rnd() % 8 : rnd() & 0177;
        poke(R.ifld << 12 | p, awkward());
        poke(R.ifld << 12 | (at & 07600) | (rnd() & 0177), awkward());
    }
    if (rnd() % 16 == 0 && at != 07777) {                                   /* ISZ X, JMP back: the ROM does all its turns in one go */
        unsigned x = rnd() & 0377;
        poke(R.ifld << 12 | (x & 0200 ? at & 07600 : 0) | (x & 0177), (rnd() & 07600) | 0177);
        poke(R.ifld << 12 | at, 02000 | x);
        poke(R.ifld << 12 | (at + 1), 05200 | (at & 0177));
    }
    return n;
}
