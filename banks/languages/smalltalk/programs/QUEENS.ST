* Eight queens on a chess board, so that none can take another. By Tim Budd, out of his Little Smalltalk 3 (queen.st). His manual says:
*
*     The Little Smalltalk system is entirely public domain, and any user is free to redistribute it in any fashion they wish.
*
* Changed for VMH11 in 2026: the form of the file, a board that is drawn, and any size of it.
*
*     Queens new show: 8
*
* Nobody is in charge here. Each queen is an object with a column of her own, and she knows only her neighbor on the left. If she cannot
* stand anywhere, she asks that one to move on, and begins again. There are 92 ways for eight: ENTER shows the next one, and Q ends it.
Class NullQueen Object
Class Queen Object row column neighbor size
Class Queens Object last size
Methods NullQueen
	first
		^true
|
	next
		"there is nobody left who could move on"
		^false
|
	checkRow: row column: column
		"we can't attack anything"
		^false
|
	result
		^List new
]
Methods Queen
	setColumn: aNumber neighbor: aQueen size: n
		column <- aNumber. neighbor <- aQueen. size <- n
|
	checkRow: testRow column: testColumn	| columnDifference |
		columnDifference <- testColumn - column.
		(row = testRow or: [row + columnDifference = testRow or: [row - columnDifference = testRow]]) ifTrue: [^true].
		^neighbor checkRow: testRow column: testColumn
|
	first
		neighbor first ifFalse: [^false].
		row <- 1.
		^self testPosition
|
	next
		^self advance and: [self testPosition]
|
	advance
		row = size ifTrue: [neighbor next ifFalse: [^false]. row <- 0].
		row <- row + 1.
		^true
|
	testPosition
		[neighbor checkRow: row column: column] whileTrue: [self advance ifFalse: [^false]].
		^true
|
	result
		^neighbor result add: row; yourself
]
Methods Queens
	size: n
		size <- n. last <- NullQueen new.
		1 to: n do: [:i | last <- Queen new setColumn: i neighbor: last size: n]
|
	draw	| rows |
		rows <- last result asArray.
		size to: 1 by: -1 do: [:r |
			rows do: [:q | (q = r ifTrue: ['Q '] ifFalse: ['. ']) show].
			self class newLine]
|
	show: n	| more count k |
		self size: n. count <- 0. more <- last first.
		[more] whileTrue: [
			count <- count + 1. 'Number ' show. count printString show. self class newLine.
			self draw.
			k <- Transcript key. (k = 81 or: [k = 113]) ifTrue: [^count].
			more <- last next].
		'That was all.' show. self class newLine.
		^count
]
