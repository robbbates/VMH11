* Ants. Many small things, and what comes of them. Written for VMH11, 2026.
*
*     [Meadow new ants: 12] forkWide: 'ants'
*
* Every ant is a process of its own, and has three rules:
*     1. Walk, and now and then turn.
*     2. If you have nothing and there is a crumb before you, take it.
*     3. If you have a crumb and there is another one before you, put yours down where you stand, and turn round.
* No ant knows of the others, and none of them knows what a heap is. Look at it again after some minutes.
* Processor stop: 3 takes one ant away. Ctrl-O and then Ctrl-C ends all of them.
Class Meadow Object rows height width random
Class Ant Object meadow row column down right crumb
Methods Meadow
	ants: n
		height <- Transcript height. width <- Transcript width. random <- Random new.
		rows <- (1 to: height) collect: [:r | self grow]. rows <- rows asArray.
		1 to: height do: [:r | Transcript row: r column: 1. (rows at: r) show].
		n timesRepeat: [[Ant new in: self] fork]
|
	grow	| s |
		"a row of the meadow. In every sixth place is a crumb"
		s <- String new: width.
		1 to: width do: [:c | s at: c put: ((self below: 6) = 0 ifTrue: [$.] ifFalse: [$ ])].
		^s
|
	below: n
		"a number from 0 to n - 1, by chance"
		^(random next: n) - 1
|
	height
		^height
|
	width
		^width
|
	crumbAt: r and: c
		^((rows at: r) at: c) = $.
|
	at: r and: c put: aChar
		(rows at: r) at: c put: aChar
|
	show: aChar at: r and: c
		Transcript row: r column: c; put: aChar asInteger
|
	showAt: r and: c
		"what lies there, without an ant"
		self show: ((rows at: r) at: c) at: r and: c
]
Methods Ant
	in: aMeadow
		meadow <- aMeadow. crumb <- false.
		row <- (meadow below: meadow height) + 1. column <- (meadow below: meadow width) + 1.
		self turn.
		[true] whileTrue: [self step. Processor yield]
|
	turn
		"one of the eight ways. 0 and 0 is none, and then it stays for a while"
		down <- (meadow below: 3) - 1. right <- (meadow below: 3) - 1
|
	step	| r c |
		(meadow below: 5) = 0 ifTrue: [self turn].
		"the meadow is round: who leaves it at one side comes in at the other"
		r <- row - 1 + down \\ meadow height + 1. c <- column - 1 + right \\ meadow width + 1.
		(meadow crumbAt: r and: c) ifFalse: [^self goTo: r and: c].
		crumb ifFalse: [crumb <- true. meadow at: r and: c put: $ . ^self goTo: r and: c].
		(meadow crumbAt: row and: column) ifFalse: [crumb <- false. meadow at: row and: column put: $.].
		down <- 0 - down. right <- 0 - right
|
	goTo: r and: c
		meadow showAt: row and: column.
		row <- r. column <- c.
		meadow show: (crumb ifTrue: [$@] ifFalse: [$*]) at: row and: column
]
