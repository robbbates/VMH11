* Programs for the library in kernel.st. BYTE's sieve, a loop, and small ones that use the library as a person would.
Class Bench Object flags
Class Fib Object
Class Account Object balance owner
Class Savings Account rate
Class NullQueen Object
Class Queen Object row column neighbor
Class Animal Object name
Class Dog Animal
Methods Bench
	loop
		1 to: 10000 do: [:i | i]
|
	loopBlock
		(1 to: 10000) do: [:i | i]
|
	sum	| s |
		s <- 0. 1 to: 10000 do: [:i | s <- i \\ 7 + 1]. ^s
|
	sieve	| count prime k |
		flags <- Array new: 8191.
		count <- 0.
		1 to: 8191 do: [:i | flags at: i put: true].
		1 to: 8191 do: [:i |
			(flags at: i) ifTrue: [
				prime <- i + i + 1.
				prime <= 8191 ifTrue: [			"(so that k stays a small number)"
					k <- i + prime.
					[k <= 8191] whileTrue: [flags at: k put: false. k <- k + prime]].
				count <- count + 1]].
		^count
|
	sorting	| r a |
		r <- Random new. a <- Array new: 100.
		1 to: 100 do: [:i | a at: i put: (r next: 1000)].
		^a sort
|
	words	| d |
		d <- Dictionary new.
		'the cat and the dog and the bird saw the cat' words do: [:w | | k |
			k <- w asSymbol. d at: k put: (d at: k ifAbsent: [0]) + 1].
		^d printString
|
	collections
		^(((1 to: 100) select: [:x | x isPrime]) collect: [:x | x * x \\ 100]) asSet size
|
	accounts	| a |
		a <- Savings new owner: 'Robb'.
		1 to: 200 do: [:i | a deposit: i \\ 9. a addInterest. a balance > 1000 ifTrue: [a withdraw: 900]].
		^a balance
|
	queens	| last |
		last <- NullQueen new.
		1 to: 8 do: [:i | last <- Queen new column: i neighbor: last].
		last first.
		^last result
]
Methods Fib
	fib: n
		^n < 2 ifTrue: [n] ifFalse: [(self fib: n - 1) + (self fib: n - 2)]
]
Methods Account
	new
		balance <- 0
|
	owner: s
		owner <- s
|
	balance
		^balance
|
	deposit: n
		balance <- balance + n
|
	withdraw: n
		n > balance ifTrue: [^self error: 'not enough money'].
		balance <- balance - n
]
Methods Savings
	rate
		^rate isNil ifTrue: [5] ifFalse: [rate]
|
	addInterest
		self deposit: balance * self rate // 100
]
Methods NullQueen
	first
		^true
|
	next
		^false
|
	checkRow: r column: c
		^false
|
	result
		^List new
]
Methods Queen
	column: n neighbor: q
		column <- n. neighbor <- q
|
	checkRow: r column: c	| d |
		d <- c - column.
		(row = r or: [row + d = r or: [row - d = r]]) ifTrue: [^true].
		^neighbor checkRow: r column: c
|
	first
		neighbor first. row <- 1.
		^self testPosition
|
	next
		^self advance and: [self testPosition]
|
	advance
		row = 8 ifTrue: [neighbor next ifFalse: [^false]. row <- 0].
		row <- row + 1.
		^true
|
	testPosition
		[neighbor checkRow: row column: column] whileTrue: [self advance ifFalse: [^false]].
		^true
|
	result
		^neighbor result add: row
]
Methods Animal
	name: s
		name <- s
|
	noise
		^'...'
|
	speak
		^name , ' says ' , self noise
]
Methods Dog
	noise
		^'woof'
|
	speak
		^super speak , '!'
]
