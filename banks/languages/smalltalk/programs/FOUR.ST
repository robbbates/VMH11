* Four in a row. By W. Gerbert (github.com/wgerbert/C4Game).
* Changed for VMH11 in 2026: it is drawn and played as text, and it only looks for a row where the last piece fell.
*
*     game := ConnectFour new
*     game play                  you have X. Say the column, 1 to 7
*     game level: 5; play        it looks five pieces ahead, and not four: better, and slower
*
* It thinks as chess programs do. It tries each of its seven moves, then each of your seven answers, and so on, and takes for granted that you always
* find your best one. alpha and beta are what each side is sure of already: as soon as a move turns out worse than that, nobody needs to know how much worse.
*
* MIT License. Copyright (c) 2020 wgerbert
*
* Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files
* (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge,
* publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so,
* subject to the following conditions:
*
* The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
*
* THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
* MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE
* FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION
* WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
*
Class ConnectFour Object board tops level order looked
Methods ConnectFour
	new
		level <- 4. order <- #(4 3 5 2 6 1 7)
|
	level: n
		level <- n max: 1
|
	clear
		"nine places a row, so that there is an edge all round. 0 is free, 1 is yours, 2 is mine, and 3 is the edge"
		board <- ByteArray new: 72. 1 to: 72 do: [:i | board at: i put: 3].
		1 to: 6 do: [:r | 1 to: 7 do: [:c | board at: r * 9 + c + 1 put: 0]].
		tops <- (1 to: 7) asArray collect: [:c | c + 10]
|
	canDrop: c
		^(board at: (tops at: c)) = 0
|
	drop: c player: p	| i |
		"the answer is the place where it lies"
		i <- tops at: c. board at: i put: p. tops at: c put: i + 9.
		^i
|
	undo: c	| i |
		i <- (tops at: c) - 9. tops at: c put: i. board at: i put: 0
|
	wins: i	| p |
		"has this piece made four in a row? Across, up, and the two ways aslant"
		p <- board at: i.
		^(self row: i step: 1 player: p) or: [(self row: i step: 9 player: p) or: [
			(self row: i step: 10 player: p) or: [self row: i step: 8 player: p]]]
|
	row: i step: s player: p	| n k |
		n <- 1.
		k <- i + s. [(board at: k) = p] whileTrue: [n <- n + 1. k <- k + s].
		k <- i - s. [(board at: k) = p] whileTrue: [n <- n + 1. k <- k - s].
		^n > 3
|
	value: c player: p depth: d alpha: alpha beta: beta	| v |
		"what this move is worth to the player who makes it: 100 and more is a win, the sooner the better"
		looked <- looked + 1.
		(self wins: (self drop: c player: p)) ifTrue: [self undo: c. ^100 + d].
		v <- d = 0 ifTrue: [0] ifFalse: [(self best: 3 - p depth: d - 1 alpha: 0 - beta beta: 0 - alpha) negated].
		self undo: c.
		^v
|
	best: p depth: d alpha: alpha beta: beta	| a any |
		"what the best move is worth. What is good for one is as bad for the other: so the answer only changes its sign on the way up"
		a <- alpha. any <- false.
		order do: [:c | (self canDrop: c) ifTrue: [
			any <- true. a <- a max: (self value: c player: p depth: d alpha: a beta: beta).
			a >= beta ifTrue: [^a]]].
		^any ifTrue: [a] ifFalse: [0]
|
	think	| best move v |
		best <- -999. looked <- 0.
		order do: [:c | (self canDrop: c) ifTrue: [
			v <- self value: c player: 2 depth: level - 1 alpha: best beta: 999.
			v > best ifTrue: [best <- v. move <- c]]].
		^move
|
	show
		6 to: 1 by: -1 do: [:r |
			1 to: 7 do: [:c | (#('. ' 'X ' 'O ') at: (board at: r * 9 + c + 1) + 1) show]. Transcript newLine].
		'1 2 3 4 5 6 7' show. Transcript newLine
|
	yours	| c |
		[c <- (Transcript ask: 'Your column? ').
		 c = 'q' ifTrue: [self error: 'you gave up'].
		 (c size = 1 and: [(c first between: $1 and: $7) and: [self canDrop: c asInteger]])] whileFalse: ['1 to 7, and one that is not full. q ends it.' showWords].
		^c asInteger
|
	play	| c |
		self clear. self show.
		21 timesRepeat: [
			(self wins: (self drop: self yours player: 1)) ifTrue: [self show. ^self say: 'You win!'].
			'I am thinking...' show. Transcript newLine.
			c <- self think.
			(self wins: (self drop: c player: 2)) ifTrue: [self show. ^self say: 'I win.'].
			self show. 'I took ' show. c printString show. '. I looked at ' show. looked printString show. self say: ' moves.'].
		self say: 'Nobody wins.'
|
	say: aString
		aString show. Transcript newLine
]
