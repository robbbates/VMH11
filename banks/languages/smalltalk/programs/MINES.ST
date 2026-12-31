* Minesweeper. By Julien Delplanque (github.com/juliendelplanque/MineSweeper).
* Changed for VMH11 in 2026: it is drawn and played as text, one says how many mines there are, and the first box is never one.
*
*     MineField new play                     8 by 8, with 10 mines
*     MineField new wide: 16 high: 12 mines: 25; play
*
* Say the row and the column of a box: 3 5 opens it. A number says how many of the eight boxes round it hold a mine. ! 3 5 puts a mark on one that you do
* not trust, or takes it away. All that is not a mine has to be opened.
*
* There is no question here what is in a box. An EmptyBox, a Mine and an OpenBox all understand clickIn:at:at:, and each does what it does.
*
* MIT License. Copyright (c) 2016 Julien Delplanque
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
Class MineBox Object
Class Mine MineBox
Class EmptyBox MineBox
Class OpenBox MineBox
Class MineField Object width height mines boxes marks left over empty mine opened
Methods MineBox
	isMine
		^false
|
	clickIn: aField at: x at: y
]
Methods Mine
	isMine
		^true
|
	clickIn: aField at: x at: y
		aField lost
]
Methods EmptyBox
	clickIn: aField at: x at: y
		"it opens, and if there is no mine round it, all its neighbors open too"
		aField open: x at: y.
		(aField minesRound: x at: y) = 0 ifTrue: [
			aField round: x at: y do: [:x2 :y2 | (aField at: x2 at: y2) isMine ifFalse: [aField click: x2 at: y2]]]
]
Methods MineField
	new
		self wide: 8 high: 8 mines: 10
|
	wide: w high: h mines: n
		width <- w. height <- h. mines <- n.
		empty <- EmptyBox new. mine <- Mine new. opened <- OpenBox new.
		boxes <- nil. marks <- Set new
|
	place: x at: y
		^y - 1 * width + x
|
	at: x at: y
		^boxes at: (self place: x at: y)
|
	hide: i	| r n |
		"the mines, but none in place i"
		r <- Random new. n <- 0.
		boxes <- Array new: width * height. 1 to: boxes size do: [:k | boxes at: k put: empty].
		left <- boxes size - mines.
		[n < mines] whileTrue: [ | k |
			k <- r next: boxes size.
			(k = i or: [(boxes at: k) isMine]) ifFalse: [boxes at: k put: mine. n <- n + 1]]
|
	round: x at: y do: aBlock
		(y - 1 max: 1) to: (y + 1 min: height) do: [:y2 |
			(x - 1 max: 1) to: (x + 1 min: width) do: [:x2 |
				(x2 = x and: [y2 = y]) ifFalse: [aBlock value: x2 value: y2]]]
|
	minesRound: x at: y	| n |
		n <- 0. self round: x at: y do: [:x2 :y2 | (self at: x2 at: y2) isMine ifTrue: [n <- n + 1]]. ^n
|
	open: x at: y
		boxes at: (self place: x at: y) put: opened. left <- left - 1.
		left = 0 ifTrue: [over <- true]
|
	lost
		over <- true
|
	click: x at: y
		boxes isNil ifTrue: [self hide: (self place: x at: y)].
		(self at: x at: y) clickIn: self at: x at: y
|
	mark: i
		(marks includes: i) ifTrue: [marks remove: i] ifFalse: [marks add: i]
|
	show
		'    ' show. 1 to: width do: [:x | (x \\ 10) printString show. ' ' show]. Transcript newLine.
		1 to: height do: [:y |
			(y < 10 ifTrue: ['  '] ifFalse: [' ']) show. y printString show. ' ' show.
			1 to: width do: [:x | (self signAt: x at: y) show. ' ' show].
			Transcript newLine]
|
	signAt: x at: y	| i |
		i <- self place: x at: y.
		(boxes notNil and: [(boxes at: i) == opened]) ifTrue: [ | n |
			n <- self minesRound: x at: y. ^n = 0 ifTrue: [' '] ifFalse: [n printString]].
		^(over and: [(boxes at: i) isMine]) ifTrue: ['*'] ifFalse: [
			(marks includes: i) ifTrue: ['!'] ifFalse: ['.']]
|
	play
		over <- false.
		[over] whileFalse: [self show. self turn: (Transcript ask: 'Row and column? ') words].
		self show.
		(left = 0 ifTrue: ['All mines are found. Well done!'] ifFalse: ['That was a mine.']) show. Transcript newLine.
		boxes <- nil. marks <- Set new
|
	turn: words	| w x y |
		w <- words.
		(w size > 0 and: [w first = 'q']) ifTrue: [self error: 'you gave up'].
		(w size > 0 and: [w first = '!']) ifTrue: [w <- w copyFrom: 2 to: w size].
		w size = 2 ifFalse: [^self say].
		y <- (w at: 1) asInteger. x <- (w at: 2) asInteger.
		((x between: 1 and: width) and: [y between: 1 and: height]) ifFalse: [^self say].
		w size < words size ifTrue: [self mark: (self place: x at: y)] ifFalse: [self click: x at: y]
|
	say
		'Two numbers, as in 3 5. With ! in front it is only a mark. q ends it.' showWords
]
