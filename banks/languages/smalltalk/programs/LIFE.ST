* The game of life, by John Conway, 1970. This one was written by Julien Delplanque (github.com/lp-smalltalk/game-of-life).
* Changed for VMH11 in 2026: how the neighbors are counted, how it is drawn, the first cells, and it goes on by itself.
*
*     GameOfLife new run                            over the whole screen. Any key ends it
*     [GameOfLife new run] forkWide: 'life'         in a window, beside all else
*     GameOfLife new runFrom: #('.#' '..#' '###')   your own first cells: this is a glider
*
* A cell with two or three neighbors lives on, one with more or fewer dies, and where three meet a new one is born. That is all.
* The first program made eight points for each cell of the board, and looked at each of them. Here only the living ones do something. Each adds 10 to
* its own place, and 1 to the eight round it. Then 3 is a birth, 12 and 13 live on, and all else above 10 dies. Nobody else is looked at, so a
* large board costs no more than a small one.
*
* MIT License. Copyright (c) 2019 Julien Delplanque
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
Class GameOfLife Object living counts touched number width height
Methods GameOfLife
	width: w height: h
		"counts is one row after the other. A row more above and below, and a column more at each side: 100 stands there, and nothing lives"
		width <- w + 2. height <- h + 2. living <- List new. number <- 0.
		counts <- ByteArray new: width * height. touched <- Array new: width * height.
		1 to: counts size do: [:i | counts at: i put: 0].
		1 to: width do: [:i | counts at: i put: 100. counts at: width * (height - 1) + i put: 100].
		1 to: height do: [:i | counts at: i * width put: 100. counts at: i - 1 * width + 1 put: 100]
|
	place: x at: y
		^y * width + x + 1
|
	isAliveAt: x at: y
		^living includes: (self place: x at: y)
|
	bearAt: x at: y
		living add: (self place: x at: y). self show: $# at: (self place: x at: y)
|
	show: aChar at: i
		Transcript row: i - 1 // width column: i - 1 \\ width; put: aChar asInteger
|
	add: n at: i	| c |
		"the first who comes to a place writes it down, so that it is looked at"
		c <- counts at: i.
		c = 0 ifTrue: [number <- number + 1. touched at: number put: i].
		c < 100 ifTrue: [counts at: i put: c + n]
|
	count: i
		self add: 10 at: i. self add: 1 at: i - 1. self add: 1 at: i + 1.
		self add: 1 at: i - width - 1. self add: 1 at: i - width. self add: 1 at: i - width + 1.
		self add: 1 at: i + width - 1. self add: 1 at: i + width. self add: 1 at: i + width + 1
|
	next
		"the next generation. Only what changes is drawn"
		living do: [:i | self count: i].
		living <- List new.
		1 to: number do: [:k | self decide: (touched at: k)].
		number <- 0
|
	decide: i	| c |
		c <- counts at: i. counts at: i put: 0.
		c = 3 ifTrue: [self show: $# at: i].
		(c = 3 or: [c = 12 or: [c = 13]]) ifTrue: [living add: i] ifFalse: [c > 9 ifTrue: [self show: $  at: i]]
|
	run
		self runFrom: #('.##' '##.' '.#.')
|
	runFrom: rows	| left top |
		self width: Transcript width height: Transcript height. Transcript clear.
		left <- width // 2 - 3. top <- height // 2 - 1.
		rows doWithIndex: [:r :y | r doWithIndex: [:c :x | c == $# ifTrue: [self bearAt: left + x at: top + y]]].
		[Transcript hasKey] whileFalse: [self next].
		Transcript key. Transcript row: height - 2 column: 1; newLine
]
