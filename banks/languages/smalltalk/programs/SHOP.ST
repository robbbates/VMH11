* An ice cream shop for one evening. By Tim Budd, out of his Little Smalltalk, version 1 (tests/sim2.st), and chapter 6 of his book of 1987. His words for it:
*
*     The source code for the Little Smalltalk System may be freely copied provided that the source of all files is acknowledged
*     and that this condition is copied with each file.
*     The Little Smalltalk System is distributed without responsibility for the performance of the program and without any guarantee of maintenance.
*
* Changed for VMH11 in 2026: the form of the file. There are no fractions here, so the money is in cents, and the time from one group to the
* next is the sum of two dice in place of a normal distribution. The evening is longer, and has the number of chairs that you say.
*
*     IceCreamStore new chairs: 15
*
* Would five more chairs pay? That is what a simulation is for: try it with 20, some times over.
* What happens is a list of blocks, each with its time. The clock jumps from one to the next, and what one does may put others on the list.
Class Simulation Object currentTime eventQueue
Class IceCreamStore Simulation profit remainingChairs rand scoops lost
Class DiscreteProbability Object weights rand max
Methods Simulation
	new
		eventQueue <- Dictionary new. currentTime <- 0
|
	time
		^currentTime
|
	addEvent: event at: eventTime
		(eventQueue includesKey: eventTime) ifFalse: [eventQueue at: eventTime put: List new].
		(eventQueue at: eventTime) add: event
|
	addEvent: event next: timeIncrement
		self addEvent: event at: currentTime + timeIncrement
|
	proceed	| list event |
		"the next thing that happens. The answer is false if there is nothing any more"
		eventQueue size = 0 ifTrue: [^false].
		currentTime <- eventQueue keys min.
		list <- eventQueue at: currentTime.
		event <- list removeFirst.
		list isEmpty ifTrue: [eventQueue removeKey: currentTime].
		event value.
		^true
]
Methods IceCreamStore
	chairs: n
		profit <- 0. lost <- 0. remainingChairs <- n. rand <- Random new.
		scoops <- DiscreteProbability new defineWeights: #(65 25 10).
		self scheduleArrival.
		[self proceed] whileTrue: [].
		self reportProfits
|
	scheduleArrival	| next |
		"the shop shuts after 60 minutes. Who is in may stay"
		next <- currentTime + (rand next: 3) + (rand next: 3) - 1.
		next < 60 ifTrue: [self addEvent: [self customerArrival: (rand next: 8)] at: next]
|
	say: aString
		(currentTime < 10 ifTrue: [' '] ifFalse: ['']) show. currentTime printString show. '  ' show. aString show. self class newLine
|
	customerArrival: size
		size <= remainingChairs
			ifTrue: [
				remainingChairs <- remainingChairs - size.
				self say: 'a group of ' , size printString , ' takes chairs'.
				self addEvent: [self customerOrder: size] next: (rand next: 3)]
			ifFalse: [
				lost <- lost + size.
				self say: 'a group of ' , size printString , ' finds no chairs, and leaves'].
		self scheduleArrival
|
	customerOrder: size	| n |
		n <- 0.
		size timesRepeat: [n <- n + scoops next].
		self say: 'the group of ' , size printString , ' orders ' , n printString , (n = 1 ifTrue: [' scoop'] ifFalse: [' scoops']).
		profit <- profit + (n * 17).
		self addEvent: [self customerLeave: size] next: (rand next: 5) + 2
|
	customerLeave: size
		self say: 'the group of ' , size printString , ' leaves'.
		remainingChairs <- remainingChairs + size
|
	reportProfits
		self say: 'profits are $' , (profit // 100) printString , '.' , (profit \\ 100 // 10) printString , (profit \\ 10) printString.
		self say: lost printString , ' people found no chair'
]
Methods DiscreteProbability
	defineWeights: anArray
		weights <- anArray. rand <- Random new. max <- anArray sum
|
	next	| index value |
		value <- rand next: max. index <- 1.
		[value > (weights at: index)] whileTrue: [value <- value - (weights at: index). index <- index + 1].
		^index
]
