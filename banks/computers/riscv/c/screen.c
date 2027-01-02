/* The screen's commands: what docs/editor.md says that the page's terminal and a Picoterm both know. */
#include <stdio.h>
#include "vmh11.h"

void screen_clear(void) { fputs("\33[2J\33[H", stdout); }
void screen_at(int row, int column) { printf("\33[%d;%dH", row, column); }
void screen_line_end(void) { fputs("\33[K", stdout); }
void screen_cursor(int on) { fputs(on ? "\33[?25h" : "\33[?25l", stdout); }
void screen_reverse(int on) { fputs(on ? "\33[7m" : "\33[0m", stdout); }
void screen_row_in(void) { fputs("\33[L", stdout); }
void screen_row_out(void) { fputs("\33[M", stdout); }
