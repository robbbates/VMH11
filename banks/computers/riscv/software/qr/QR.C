/* A text in, and a QR code on the screen, for a phone to read.
      qr                        asks for the text
      qr HTTPS://VMH11.EXAMPLE  takes what stands behind its name
   The hard part is Project Nayuki's: qrcodegen.c, as it came. This only asks and draws. */
#include <stdio.h>
#include <string.h>
#include "qrcodegen.h"
#include "vmh11.h"

#define ROWS 24
/* A character is twice as high as wide, so half of one is a square. Which characters have halves depends on the terminal, as in CHIP-8: docs/chip8.md */
static const struct { unsigned char upper, lower, both; const char *name; } HALVES[] = {
    { 0xDF, 0xDC, 0xDB, "CP437: a PC, the simulator" }, { 0x95, 0xA2, 0xA0, "a Picoterm as it comes" } };
#define BIGGEST 6                       /* version 6 is 41 squares wide. With its border that is what 24 rows of halves have room for */

static unsigned char code[qrcodegen_BUFFER_LEN_FOR_VERSION(BIGGEST)], work[qrcodegen_BUFFER_LEN_FOR_VERSION(BIGGEST)];

/* Light squares are the ones that are drawn, for the screen is dark. Around the code it has to be light too */
static int light(int x, int y, int border) {
    int size = qrcodegen_getSize(code);
    return x >= -border && y >= -border && x < size + border && y < size + border && !qrcodegen_getModule(code, x, y);
}

static void halves(int kind) {          /* two squares in each character, one above the other */
    int size = qrcodegen_getSize(code), border = (2 * ROWS - size) / 2;
    if (border > 4) border = 4;
    for (int row = 0; 2 * row < size + 2 * border; row++) {
        screen_at(row + 1, 1);
        for (int x = -border; x < size + border; x++) {
            int y = 2 * row - border, is = light(x, y, border) | light(x, y + 1, border) << 1;
            putchar(is == 3 ? HALVES[kind].both : is == 2 ? HALVES[kind].lower : is == 1 ? HALVES[kind].upper : ' ');
        }
    }
}

static int letters(void) {              /* any terminal: each square is ## */
    int size = qrcodegen_getSize(code);
    if (size + 2 > ROWS) return 0;
    for (int y = -1; y <= size; y++) {
        screen_at(y + 2, 1);
        for (int x = -2; x < size + 2; x++) fputs(light(x, y, 2) ? "##" : "  ", stdout);
    }
    return 1;
}

static void note(int row, const char *text) { screen_at(row, 55); fputs(text, stdout); }

int main(int argc, char **argv) {
    char text[128] = "";
    if (argc > 1)
        for (int i = 1; i < argc; i++) { strcat(text, argv[i]); if (i + 1 < argc) strcat(text, " "); }
    else {
        printf("What should it say? ");
        if (!fgets(text, sizeof text, stdin)) return 1;
        text[strcspn(text, "\n")] = 0;
    }
    if (!*text) return 0;
    /* A code is laid over one of eight patterns, so that no large areas are of one kind, and it says which. qrcodegen_Mask_AUTO would draw all eight and keep the best.
       That takes eight times as long, 11 seconds for HELLO, and a phone reads any of them. So it is always the chessboard, number 0 */
    if (!qrcodegen_encodeText(text, work, code, qrcodegen_Ecc_LOW, 1, BIGGEST, qrcodegen_Mask_0, true)) {
        printf("That is too long\n");
        return 1;
    }
    for (int kind = 0;; kind = (kind + 1) % 3) {
        screen_clear();
        screen_cursor(0);
        int drawn = kind < 2 ? (halves(kind), 1) : letters();
        note(2, kind < 2 ? HALVES[kind].name : "any terminal");
        note(4, "Tab   other characters");
        note(5, "Enter the end");
        if (!drawn) note(7, "Too large for these");
        int key;
        do key = key_get(); while (key != 9 && key != 13);
        if (key == 13) break;
    }
    screen_clear();
    screen_cursor(1);
    return 0;
}
