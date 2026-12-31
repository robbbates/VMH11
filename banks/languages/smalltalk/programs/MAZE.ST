* A maze. By Sam Wilson for Flux Federation (github.com/samWson/mazes-for-programmers), after Jamis Buck's book Mazes for Programmers, 2015.
* Changed for VMH11 in 2026: two of its ways to dig, one byte for each room, and it draws as it goes.
*
*     maze := Maze new wide: 9 high: 9
*     maze show
*     maze solve                 the shortest way from the first room to the last, with a * in each room of it
*     maze binaryTree; show      dug in the other way. Can you see what is wrong with it? Look at the last row, and at the last column
*
* sidewinder goes along each row and throws a coin in every room: on to the east, or stop here and dig down from one of the rooms that were just joined.
* So there is always one way from any room to any other, and only one. The way out is found as water would find it: from the first room into all that are
* next to it, from those into the next ones, and each room remembers how far it is.
*
* MIT License. Copyright (c) 2019 Flux Federation Ltd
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
Class Maze Object width height links distances way random
Methods Maze
	wide: w high: h
		width <- w. height <- h. random <- Random new. self sidewinder
|
	clear
		"each room's byte: 1 if one can go east, and 2 if one can go south"
		links <- ByteArray new: width * height. 1 to: links size do: [:i | links at: i put: 0].
		way <- Set new
|
	at: x and: y
		^y - 1 * width + x
|
	link: i to: way2
		links at: i put: (links at: i) + way2
|
	sidewinder
		self clear.
		1 to: height do: [:y | self sidewinder: y]
|
	sidewinder: y	| run |
		"one row. run is where the rooms begin that are joined"
		run <- 1.
		1 to: width do: [:x |
			(self shouldCloseAt: x and: y)
				ifTrue: [self closeFrom: run to: x in: y. run <- x + 1]
				ifFalse: [self link: (self at: x and: y) to: 1]]
|
	closeFrom: a to: b in: y
		y < height ifTrue: [self link: (self at: a - 1 + (random next: b - a + 1) and: y) to: 2]
|
	shouldCloseAt: x and: y
		^x = width or: [y < height and: [(random next: 2) = 1]]
|
	binaryTree
		"each room by itself: south or east, by chance"
		self clear.
		1 to: height do: [:y | 1 to: width do: [:x |
			(x < width and: [y = height or: [(random next: 2) = 1]])
				ifTrue: [self link: (self at: x and: y) to: 1]
				ifFalse: [y < height ifTrue: [self link: (self at: x and: y) to: 2]]]]
|
	from: i do: aBlock
		"all rooms that one can go to from this one"
		(links at: i) odd ifTrue: [aBlock value: i + 1].
		(links at: i) > 1 ifTrue: [aBlock value: i + width].
		(i > 1 and: [(links at: i - 1) odd]) ifTrue: [aBlock value: i - 1].
		(i > width and: [(links at: i - width) > 1]) ifTrue: [aBlock value: i - width]
|
	measure	| frontier |
		"how far is each room from the first one?"
		distances <- Array new: links size. distances at: 1 put: 0.
		frontier <- List new. frontier add: 1.
		[frontier isEmpty] whileFalse: [frontier <- self after: frontier]
|
	after: rooms	| next |
		"all rooms next to these where nobody was yet"
		next <- List new.
		rooms do: [:i | self from: i do: [:k |
			(distances at: k) isNil ifTrue: [distances at: k put: (distances at: i) + 1. next add: k]]].
		^next
|
	solve	| i |
		self measure. way <- Set new.
		i <- links size.
		[way add: i. i = 1] whileFalse: [i <- self before: i].
		self show.
		(distances at: links size) printString show. ' steps' show. Transcript newLine
|
	before: i
		"the room next to this one that is one step nearer"
		self from: i do: [:k | (distances at: k) < (distances at: i) ifTrue: [^k]]
|
	show
		'+' show. width timesRepeat: ['---+' show]. Transcript newLine.
		1 to: height do: [:y | self upper: y. self lower: y]
|
	upper: y	| i |
		'|' show.
		1 to: width do: [:x |
			i <- self at: x and: y.
			((way includes: i) ifTrue: [' * '] ifFalse: ['   ']) show.
			((links at: i) odd ifTrue: [' '] ifFalse: ['|']) show].
		Transcript newLine
|
	lower: y
		'+' show.
		1 to: width do: [:x | ((links at: (self at: x and: y)) > 1 ifTrue: ['   +'] ifFalse: ['---+']) show].
		Transcript newLine
]
