/*
 ============================================================================
 Name        : 2048.c
 Author      : Maurits van der Schee
 Description : Console version of the game "2048" for GNU/Linux
 ============================================================================

 CHANGED FOR VMH11 in January 2027. The rules of the game are as they were.
 - There are no colors. So a tile has a frame, and its number tells it.
 - The keys come from key_read, and the time from wait_ms, both in vmh11.h. So
   there is no termios.h and no signal.h: Ctrl-C is the ROM's.
 - The original: https://github.com/mevdschee/2048.c at 6e6255c
 */

#include <stdio.h>		  // defines: printf, puts
#include <stdlib.h>		  // defines: EXIT_SUCCESS
#include <string.h>		  // defines: strcmp
#include <stdbool.h>	  // defines: true, false
#include <stdint.h>		  // defines: uint8_t, uint32_t
#include "vmh11.h"		  // defines: key_read, wait_ms, chance, screen_at

#define SIZE 4

uint8_t getDigitCount(uint32_t number)
{
	uint8_t count = 0;
	do
	{
		number /= 10;
		count += 1;
	} while (number);
	return count;
}

#define LEFT 25 // the board stands in the middle

void drawLine(uint8_t row, const char *piece)
{
	uint8_t x;
	screen_at(row, LEFT);
	for (x = 0; x < SIZE; x++)
	{
		fputs(piece, stdout);
	}
	putchar(*piece);
}

void drawNote(const char *text) // below the board
{
	screen_at(22, LEFT);
	printf("%-30s", text);
}

void drawFrame(void) // once, for it stays
{
	uint8_t y;
	screen_clear();
	for (y = 0; y < 4 * SIZE; y++)
	{
		drawLine(4 + y, y % 4 ? "|       " : "+-------");
	}
	drawLine(4 + y, "+-------");
}

void drawBoard(uint8_t board[SIZE][SIZE], uint32_t score)
{
	static uint8_t shown[SIZE][SIZE]; // what is on the screen. Only a row that is different is drawn: the serial line takes its time
	uint8_t x, y;
	screen_at(2, LEFT);
	printf("2048 %20u pts", (unsigned)score);
	for (y = 0; y < SIZE; y++)
	{
		for (x = 0; x < SIZE && shown[x][y] == board[x][y]; x++);
		if (x == SIZE)
		{
			continue;
		}
		screen_at(6 + 4 * y, LEFT);
		for (x = 0; x < SIZE; x++)
		{
			shown[x][y] = board[x][y];
			if (board[x][y] != 0)
			{
				uint32_t number = 1 << board[x][y];
				uint8_t t = 7 - getDigitCount(number);
				printf("|%*s%u%*s", t - t / 2, "", (unsigned)number, t / 2, "");
			}
			else
			{
				fputs("|       ", stdout);
			}
		}
		putchar('|');
	}
	drawNote("The arrows, r again, q the end");
}

uint8_t findTarget(uint8_t array[SIZE], uint8_t x, uint8_t stop)
{
	uint8_t t;
	// if the position is already on the first, don't evaluate
	if (x == 0)
	{
		return x;
	}
	for (t = x - 1;; t--)
	{
		if (array[t] != 0)
		{
			if (array[t] != array[x])
			{
				// merge is not possible, take next position
				return t + 1;
			}
			return t;
		}
		else
		{
			// we should not slide further, return this one
			if (t == stop)
			{
				return t;
			}
		}
	}
	// we did not find a target
	return x;
}

bool slideArray(uint8_t array[SIZE], uint32_t *score)
{
	bool success = false;
	uint8_t x, t, stop = 0;

	for (x = 0; x < SIZE; x++)
	{
		if (array[x] != 0)
		{
			t = findTarget(array, x, stop);
			// if target is not original position, then move or merge
			if (t != x)
			{
				// if target is zero, this is a move
				if (array[t] == 0)
				{
					array[t] = array[x];
				}
				else if (array[t] == array[x])
				{
					// merge (increase power of two)
					array[t]++;
					// increase score
					*score += 1 << array[t];
					// set stop to avoid double merge
					stop = t + 1;
				}
				array[x] = 0;
				success = true;
			}
		}
	}
	return success;
}

void rotateBoard(uint8_t board[SIZE][SIZE])
{
	uint8_t i, j, n = SIZE;
	uint8_t tmp;
	for (i = 0; i < n / 2; i++)
	{
		for (j = i; j < n - i - 1; j++)
		{
			tmp = board[i][j];
			board[i][j] = board[j][n - i - 1];
			board[j][n - i - 1] = board[n - i - 1][n - j - 1];
			board[n - i - 1][n - j - 1] = board[n - j - 1][i];
			board[n - j - 1][i] = tmp;
		}
	}
}

bool moveUp(uint8_t board[SIZE][SIZE], uint32_t *score)
{
	bool success = false;
	uint8_t x;
	for (x = 0; x < SIZE; x++)
	{
		success |= slideArray(board[x], score);
	}
	return success;
}

bool moveLeft(uint8_t board[SIZE][SIZE], uint32_t *score)
{
	bool success;
	rotateBoard(board);
	success = moveUp(board, score);
	rotateBoard(board);
	rotateBoard(board);
	rotateBoard(board);
	return success;
}

bool moveDown(uint8_t board[SIZE][SIZE], uint32_t *score)
{
	bool success;
	rotateBoard(board);
	rotateBoard(board);
	success = moveUp(board, score);
	rotateBoard(board);
	rotateBoard(board);
	return success;
}

bool moveRight(uint8_t board[SIZE][SIZE], uint32_t *score)
{
	bool success;
	rotateBoard(board);
	rotateBoard(board);
	rotateBoard(board);
	success = moveUp(board, score);
	rotateBoard(board);
	return success;
}

bool findPairDown(uint8_t board[SIZE][SIZE])
{
	bool success = false;
	uint8_t x, y;
	for (x = 0; x < SIZE; x++)
	{
		for (y = 0; y < SIZE - 1; y++)
		{
			if (board[x][y] == board[x][y + 1])
				return true;
		}
	}
	return success;
}

uint8_t countEmpty(uint8_t board[SIZE][SIZE])
{
	uint8_t x, y;
	uint8_t count = 0;
	for (x = 0; x < SIZE; x++)
	{
		for (y = 0; y < SIZE; y++)
		{
			if (board[x][y] == 0)
			{
				count++;
			}
		}
	}
	return count;
}

bool gameEnded(uint8_t board[SIZE][SIZE])
{
	bool ended = true;
	if (countEmpty(board) > 0)
		return false;
	if (findPairDown(board))
		return false;
	rotateBoard(board);
	if (findPairDown(board))
		ended = false;
	rotateBoard(board);
	rotateBoard(board);
	rotateBoard(board);
	return ended;
}

void addRandom(uint8_t board[SIZE][SIZE])
{
	static bool initialized = false;
	uint8_t x, y;
	uint8_t r, len = 0;
	uint8_t n, list[SIZE * SIZE][2];

	if (!initialized)
	{
		srand(chance());
		initialized = true;
	}

	for (x = 0; x < SIZE; x++)
	{
		for (y = 0; y < SIZE; y++)
		{
			if (board[x][y] == 0)
			{
				list[len][0] = x;
				list[len][1] = y;
				len++;
			}
		}
	}

	if (len > 0)
	{
		r = rand() % len;
		x = list[r][0];
		y = list[r][1];
		n = (rand() % 10) / 9 + 1;
		board[x][y] = n;
	}
}

void initBoard(uint8_t board[SIZE][SIZE])
{
	uint8_t x, y;
	for (x = 0; x < SIZE; x++)
	{
		for (y = 0; y < SIZE; y++)
		{
			board[x][y] = 0;
		}
	}
	addRandom(board);
	addRandom(board);
}

bool testSucceed()
{
	uint8_t array[SIZE];
	// these are exponents with base 2 (1=2 2=4 3=8)
	// data holds per line: 4x IN, 4x OUT, 1x POINTS
	uint8_t data[] = {
		0, 0, 0, 1, 1, 0, 0, 0, 0,
		0, 0, 1, 1, 2, 0, 0, 0, 4,
		0, 1, 0, 1, 2, 0, 0, 0, 4,
		1, 0, 0, 1, 2, 0, 0, 0, 4,
		1, 0, 1, 0, 2, 0, 0, 0, 4,
		1, 1, 1, 0, 2, 1, 0, 0, 4,
		1, 0, 1, 1, 2, 1, 0, 0, 4,
		1, 1, 0, 1, 2, 1, 0, 0, 4,
		1, 1, 1, 1, 2, 2, 0, 0, 8,
		2, 2, 1, 1, 3, 2, 0, 0, 12,
		1, 1, 2, 2, 2, 3, 0, 0, 12,
		3, 0, 1, 1, 3, 2, 0, 0, 4,
		2, 0, 1, 1, 2, 2, 0, 0, 4};
	uint8_t *in, *out, *points;
	uint8_t t, tests;
	uint8_t i;
	bool success = true;
	uint32_t score;

	tests = (sizeof(data) / sizeof(data[0])) / (2 * SIZE + 1);
	for (t = 0; t < tests; t++)
	{
		in = data + t * (2 * SIZE + 1);
		out = in + SIZE;
		points = in + 2 * SIZE;
		for (i = 0; i < SIZE; i++)
		{
			array[i] = in[i];
		}
		score = 0;
		slideArray(array, &score);
		for (i = 0; i < SIZE; i++)
		{
			if (array[i] != out[i])
			{
				success = false;
			}
		}
		if (score != *points)
		{
			success = false;
		}
		if (success == false)
		{
			for (i = 0; i < SIZE; i++)
			{
				printf("%u ", (unsigned)in[i]);
			}
			printf("=> ");
			for (i = 0; i < SIZE; i++)
			{
				printf("%u ", (unsigned)array[i]);
			}
			printf("(%u points) expected ", (unsigned)score);
			for (i = 0; i < SIZE; i++)
			{
				printf("%u ", (unsigned)in[i]);
			}
			printf("=> ");
			for (i = 0; i < SIZE; i++)
			{
				printf("%u ", (unsigned)out[i]);
			}
			printf("(%u points)\n", *points);
			break;
		}
	}
	if (success)
	{
		printf("All %u tests executed successfully\n", tests);
	}
	return success;
}

int main(int argc, char *argv[])
{
	uint8_t board[SIZE][SIZE];
	uint32_t score = 0;
	int c;
	bool success;

	// "2048 test" tries the rules
	if (argc > 1 && strcmp(argv[1], "test") == 0)
	{
		return testSucceed() ? EXIT_SUCCESS : EXIT_FAILURE;
	}

	drawFrame();
	screen_cursor(0);

	initBoard(board);
	drawBoard(board, score);
	while (true)
	{
		c = key_read();
		switch (c)
		{
		case '4':
		case 'a':
		case 'h':
		case KEY_LEFT:
			success = moveLeft(board, &score);
			break;
		case '6':
		case 'd':
		case 'l':
		case KEY_RIGHT:
			success = moveRight(board, &score);
			break;
		case '8':
		case 'w':
		case 'k':
		case KEY_UP:
			success = moveUp(board, &score);
			break;
		case '2':
		case 's':
		case 'j':
		case KEY_DOWN:
			success = moveDown(board, &score);
			break;
		default:
			success = false;
		}
		if (success)
		{
			drawBoard(board, score);
			wait_ms(150);
			addRandom(board);
			drawBoard(board, score);
			if (gameEnded(board))
			{
				drawNote("GAME OVER");
				break;
			}
		}
		if (c == 'q')
		{
			drawNote("QUIT? (y/n)");
			c = key_read();
			if (c == 'y')
			{
				break;
			}
			drawBoard(board, score);
		}
		if (c == 'r')
		{
			drawNote("RESTART? (y/n)");
			c = key_read();
			if (c == 'y')
			{
				initBoard(board);
				score = 0;
			}
			drawBoard(board, score);
		}
	}
	screen_at(23, 1);
	screen_cursor(1);

	return EXIT_SUCCESS;
}
