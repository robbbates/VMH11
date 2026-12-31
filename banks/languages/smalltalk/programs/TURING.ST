* A Turing machine. By Jan Gray, University of Waterloo, out of Tim Budd's Little Smalltalk, version 1 (tests/turing.st). Tim Budd's words for it:
*
*     The source code for the Little Smalltalk System may be freely copied provided that the source of all files is acknowledged
*     and that this condition is copied with each file.
*     The Little Smalltalk System is distributed without responsibility for the performance of the program and without any guarantee of maintenance.
*
* Changed for VMH11 in 2026: the form of the file, the two examples, and L and R are the moves themselves.
*
*     Turing new small          makes small letters of six big ones
*     Turing new beaver         the busy beaver of three states: it writes six 1s on an empty tape, and stops by itself
*
* It has a tape, a state, and a table that says for each state and each sign what to write, or L or R for a step, and which state comes next.
* Alan Turing showed in 1936 that whatever can be reckoned at all, such a machine can reckon.
Class Turing Object
Class TuringMachine Object tape state delta
Class Pair Object state symbol
Class TransitionTable Dictionary
Class Tape Object tape position
Methods Turing
	small	| tm |
		tm <- TuringMachine new. tm start.
		tm delta state: 0 input: $# nextState: 1 output: $L.
		tm delta state: 1 input: $I nextState: 1 output: $i.
		tm delta state: 1 input: $i nextState: 1 output: $L.
		tm delta state: 1 input: $# nextState: 2 output: $R.
		tm delta state: 2 input: $i nextState: 2 output: $R.
		tm delta state: 2 input: $# nextState: 'halt' output: $#.
		tm tape: 'IIIIII'.
		tm delta show.
		tm run
|
	beaver	| tm |
		"each state of the real one writes and moves. This machine does one of the two at a time, so each has a second state to move in"
		tm <- TuringMachine new. tm start.
		self beaver: tm delta from: 0 on: $# move: $R to: 1.
		self beaver: tm delta from: 0 on: $1 move: $L to: 2.
		self beaver: tm delta from: 1 on: $# move: $L to: 0.
		self beaver: tm delta from: 1 on: $1 move: $R to: 1.
		self beaver: tm delta from: 2 on: $# move: $L to: 1.
		self beaver: tm delta from: 2 on: $1 move: $R to: 'halt'.
		tm tape: '#######'. tm tape goTo: 5.
		tm delta show.
		tm run
|
	beaver: delta from: s on: c move: m to: next	| s2 |
		"write a 1 and go to a state that only moves. It has a number of its own"
		s2 <- s * 2 + (c = $1 ifTrue: [11] ifFalse: [10]).
		c = $1 ifTrue: [delta state: s input: c nextState: next output: m]
			ifFalse: [delta state: s input: c nextState: s2 output: $1. delta state: s2 input: $1 nextState: next output: m]
]
Methods TuringMachine
	start
		delta <- TransitionTable new. self tape: ''. state <- 0
|
	tape: aString
		tape <- Tape new with: aString
|
	tape
		^tape
|
	delta
		^delta
|
	step	| next |
		next <- delta atState: state input: tape read.
		state <- next state.
		next symbol isNil ifTrue: [^self].
		next symbol = $L ifTrue: [^tape left].
		next symbol = $R ifTrue: [^tape right].
		tape write: next symbol
|
	run
		state <- 0. self show.
		[state isKindOf: Integer] whileTrue: [self step. self show]
|
	show
		'State ' show. state asString show. '	Tape ' show. tape printString show. self class newLine
]
Methods Pair
	state: aState symbol: aSymbol
		state <- aState. symbol <- aSymbol
|
	state
		^state
|
	symbol
		^symbol
|
	= aPair
		^state = aPair state and: [symbol = aPair symbol]
|
	hash
		"two that are the same must have the same number, or the table does not find them"
		^state hash + symbol asInteger
|
	asString
		^state asString , '	' , (symbol isNil ifTrue: [''] ifFalse: [symbol asString])
]
Methods TransitionTable
	state: aState input: in nextState: nextState output: out
		self at: (Pair new state: aState symbol: in) put: (Pair new state: nextState symbol: out)
|
	atState: aState input: in
		^self at: (Pair new state: aState symbol: in) ifAbsent: [Pair new state: 'hung' symbol: nil]
|
	show
		'State	Read	Next	Write' show. self class newLine.
		self associationsDo: [:x :y | x asString show. '	' show. y asString show. self class newLine]
]
Methods Tape
	with: aString
		tape <- '#' , aString , '#'. position <- tape size
|
	goTo: n
		position <- n
|
	read
		^tape at: position
|
	write: aChar
		tape at: position put: aChar
|
	left
		position > 1 ifTrue: [position <- position - 1]
|
	right
		position = tape size ifTrue: [tape <- tape , '#'].
		position <- position + 1
|
	printString
		^(tape copyFrom: 1 to: position - 1) , '{' , (tape at: position) asString , '}' , (tape copyFrom: position + 1 to: tape size)
]
