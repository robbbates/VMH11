* A small Smalltalk library, and not the one that the ROM has. tools/test_smalltalk.py has the ROM compile every method of it.
* Its form is Budd's file-in format, and many of its messages are those of his Little Smalltalk 3, which is in the
* public domain.
*
* <n a b> is primitive n. A method that ends without ^ answers self.
Class Object
Class Class Object name superNumber number instanceSize variables
Class UndefinedObject Object
Class Boolean Object
Class True Boolean
Class False Boolean
Class Magnitude Object
Class Char Magnitude
Class Integer Magnitude
Class Block Object code env argCount
Class Collection Object
Class Array Collection
Class ByteArray Array
Class String ByteArray
Class Symbol String
Class Interval Collection lower upper step
Class List Collection first last
Class Link Object value next
Class Dictionary Collection keys values count
Class Set Dictionary
Class Process Object stack window
Class Semaphore Object count waiting
Class Env Object
Class Random Object seed
Methods Object
	== other
		^<1 self other>
|
	~~ other
		^(self == other) not
|
	= other
		^self == other
|
	~= other
		^(self = other) not
|
	hash
		^<2 self>
|
	class
		^<3 self>
|
	new
|
	basicSize
		^<4 self>
|
	basicAt: i
		^<5 self i>
|
	basicAt: i put: v
		^<6 self i v>
|
	isNil
		^false
|
	notNil
		^true
|
	isKindOf: aClass
		^self class inheritsFrom: aClass
|
	isMemberOf: aClass
		^self class == aClass
|
	respondsTo: aSymbol
		^<7 (self class) aSymbol> notNil
|
	perform: aSymbol
		^<8 self aSymbol>
|
	perform: aSymbol with: x
		^<9 self aSymbol x>
|
	copy	| new |
		new <- <10 (self class) (self basicSize)>.
		1 to: self basicSize do: [:i | new basicAt: i put: (self basicAt: i)].
		^new
|
	printString	| n |
		n <- self class name asString.
		^((n at: 1) isVowel ifTrue: ['an '] ifFalse: ['a ']) , n
|
	displayString
		^self printString
|
	print
		self printString show. <11 10>
|
	display
		self displayString show. <11 10>
|
	error: aString
		^<12 self aString>
|
	doesNotUnderstand: aSymbol
		^self error: self printString , ' does not understand #' , aSymbol
|
	inspect	| c |
		self print.
		c <- self class allVariables.
		1 to: c size do: [:i | (c at: i) show. ': ' show. (self basicAt: i) print]
]
Methods Class
	new
		^<10 self instanceSize> new
|
	new: n
		^<10 self n>
|
	name
		^name
|
	printString
		^name asString
|
	superclass
		^superNumber isNil ifTrue: [nil] ifFalse: [<13 superNumber>]
|
	inheritsFrom: aClass	| c |
		c <- self.
		[c notNil] whileTrue: [c == aClass ifTrue: [^true]. c <- c superclass].
		^false
|
	subclass: aSymbol
		^self subclass: aSymbol with: ''
|
	subclass: aSymbol with: names
		^<14 self aSymbol (names words)>
|
	variables
		^variables
|
	allVariables
		^superNumber isNil ifTrue: [variables] ifFalse: [self superclass allVariables , variables]
|
	messages	| list |
		list <- List new.
		<15 self [:s | list add: s]>.
		^list
|
	browse
		self print. self messages sort do: [:m | m show. ' ' show]
|
	view: aSymbol
		<16 self aSymbol>
|
	edit: aSymbol
		<17 self aSymbol>
|
	compile: aString
		^<18 self aString>
|
	remove: aSymbol
		<19 self aSymbol>
|
	fileOut
		<20 self>
]
Methods UndefinedObject
	isNil
		^true
|
	notNil
		^false
|
	printString
		^'nil'
]
Methods Boolean
	ifTrue: a
		^self ifTrue: a ifFalse: [nil]
|
	ifFalse: a
		^self ifTrue: [nil] ifFalse: a
|
	ifFalse: a ifTrue: b
		^self ifTrue: b ifFalse: a
|
	and: a
		^self ifTrue: a ifFalse: [false]
|
	or: a
		^self ifTrue: [true] ifFalse: a
]
Methods True
	ifTrue: a ifFalse: b
		^a value
|
	not
		^false
|
	& other
		^other
|
	| other
		^true
|
	printString
		^'true'
]
Methods False
	ifTrue: a ifFalse: b
		^b value
|
	not
		^true
|
	& other
		^false
|
	| other
		^other
|
	printString
		^'false'
]
Methods Magnitude
	> other
		^other < self
|
	<= other
		^(other < self) not
|
	>= other
		^(self < other) not
|
	between: a and: b
		^self >= a and: [self <= b]
|
	max: other
		^self < other ifTrue: [other] ifFalse: [self]
|
	min: other
		^self < other ifTrue: [self] ifFalse: [other]
]
Methods Char
	asInteger
		^<21 self>
|
	< other
		^self asInteger < other asInteger
|
	isVowel
		^'aeiouAEIOU' includes: self
|
	isLetter
		^(self between: $a and: $z) or: [self between: $A and: $Z]
|
	isDigit
		^self between: $0 and: $9
|
	digitValue
		^self asInteger - 48
|
	asString	| s |
		s <- String new: 1. s at: 1 put: self. ^s
|
	asUppercase
		^(self between: $a and: $z) ifTrue: [(self asInteger - 32) asChar] ifFalse: [self]
|
	displayString
		^self asString
|
	printString
		^'$' , self asString
]
Methods Integer
	+ n
		^<30 self n>
|
	- n
		^<31 self n>
|
	* n
		^<32 self n>
|
	// n
		^<33 self n>
|
	\\ n
		^<34 self n>
|
	/ n
		^self // n
|
	< n
		^<35 self n>
|
	> n
		^<36 self n>
|
	<= n
		^<37 self n>
|
	>= n
		^<38 self n>
|
	= n
		^self == n
|
	bitAnd: n
		^<39 self n>
|
	bitOr: n
		^<40 self n>
|
	bitXor: n
		^<41 self n>
|
	bitShift: n
		^<42 self n>
|
	abs
		^self < 0 ifTrue: [0 - self] ifFalse: [self]
|
	negated
		^0 - self
|
	sign
		^self < 0 ifTrue: [-1] ifFalse: [self = 0 ifTrue: [0] ifFalse: [1]]
|
	even
		^self \\ 2 = 0
|
	odd
		^self \\ 2 = 1
|
	squared
		^self * self
|
	sqrt	| r |
		r <- 0.
		[(r + 1) squared <= self] whileTrue: [r <- r + 1].
		^r
|
	isPrime	| d |
		self < 2 ifTrue: [^false].
		d <- 2.
		[d * d <= self] whileTrue: [self \\ d = 0 ifTrue: [^false]. d <- d + 1].
		^true
|
	gcd: n
		^n = 0 ifTrue: [self abs] ifFalse: [n gcd: self \\ n]
|
	factorial
		^self < 2 ifTrue: [1] ifFalse: [self * (self - 1) factorial]
|
	asChar
		^<22 self>
|
	asString
		^<23 self 10>
|
	radix: b
		^<23 self b>
|
	printString
		^self asString
|
	to: n
		^Interval new from: self to: n by: 1
|
	to: n by: s
		^Interval new from: self to: n by: s
|
	to: n do: aBlock	| i |
		i <- self.
		[i <= n] whileTrue: [aBlock value: i. i <- i + 1]
|
	to: n by: s do: aBlock
		(self to: n by: s) do: aBlock
|
	timesRepeat: aBlock	| i |
		i <- self.
		[i > 0] whileTrue: [aBlock value. i <- i - 1]
]
Methods Block
	value
		^<50 self>
|
	value: a
		^<51 self a>
|
	value: a value: b
		^<52 self a b>
|
	value: a value: b value: c
		^<53 self a b c>
|
	whileTrue: aBlock
		[self value] whileTrue: [aBlock value]
|
	whileFalse: aBlock
		[self value not] whileTrue: [aBlock value]
|
	repeat
		[true] whileTrue: [self value]
|
	fork
		^self forkIn: nil
|
	forkIn: aWindow
		^<54 self aWindow>
]
Methods Collection
	add: x
		^self error: 'cannot add'
|
	addAll: c
		c do: [:x | self add: x]
|
	size	| n |
		n <- 0. self do: [:x | n <- n + 1]. ^n
|
	isEmpty
		^self size = 0
|
	notEmpty
		^self isEmpty not
|
	includes: v
		self do: [:x | x = v ifTrue: [^true]].
		^false
|
	inject: v into: aBlock	| r |
		r <- v. self do: [:x | r <- aBlock value: r value: x]. ^r
|
	sum
		^self inject: 0 into: [:a :b | a + b]
|
	max
		^self inject: self any into: [:a :b | a max: b]
|
	min
		^self inject: self any into: [:a :b | a min: b]
|
	any
		self do: [:x | ^x].
		^nil
|
	occurrencesOf: v
		^self inject: 0 into: [:n :x | x = v ifTrue: [n + 1] ifFalse: [n]]
|
	do: aBlock separatedBy: other	| go |
		go <- false.
		self do: [:x | go ifTrue: [other value]. go <- true. aBlock value: x]
|
	collect: aBlock	| r |
		r <- List new. self do: [:x | r add: (aBlock value: x)]. ^r
|
	select: aBlock	| r |
		r <- List new. self do: [:x | (aBlock value: x) ifTrue: [r add: x]]. ^r
|
	reject: aBlock
		^self select: [:x | (aBlock value: x) not]
|
	detect: aBlock
		^self detect: aBlock ifNone: [self error: 'nothing found']
|
	detect: aBlock ifNone: other
		self do: [:x | (aBlock value: x) ifTrue: [^x]].
		^other value
|
	asArray	| a i |
		a <- Array new: self size. i <- 0.
		self do: [:x | i <- i + 1. a at: i put: x].
		^a
|
	asList
		^List new addAll: self
|
	asSet
		^Set new addAll: self
|
	sort
		^self sort: [:a :b | a < b]
|
	sort: aBlock
		^self asArray sort: aBlock
|
	printString	| s |
		s <- self class name asString , ' ('.
		self do: [:x | s <- s , x printString , ' '].
		^s , ')'
]
Methods Array
	at: i
		^<24 self i>
|
	at: i put: v
		^<25 self i v>
|
	size
		^self basicSize
|
	do: aBlock
		1 to: self size do: [:i | aBlock value: (self at: i)]
|
	doWithIndex: aBlock
		1 to: self size do: [:i | aBlock value: (self at: i) value: i]
|
	reverseDo: aBlock	| i |
		i <- self size.
		[i > 0] whileTrue: [aBlock value: (self at: i). i <- i - 1]
|
	collect: aBlock	| r |
		r <- Array new: self size.
		1 to: self size do: [:i | r at: i put: (aBlock value: (self at: i))].
		^r
|
	, other	| r n |
		n <- self size.
		r <- self class new: n + other size.
		1 to: n do: [:i | r at: i put: (self at: i)].
		1 to: other size do: [:i | r at: n + i put: (other at: i)].
		^r
|
	copyFrom: a to: b	| r |
		r <- self class new: (b - a + 1 max: 0).
		a to: b do: [:i | r at: i - a + 1 put: (self at: i)].
		^r
|
	indexOf: v
		1 to: self size do: [:i | (self at: i) = v ifTrue: [^i]].
		^0
|
	first
		^self at: 1
|
	last
		^self at: self size
|
	reverse	| r n |
		n <- self size. r <- self class new: n.
		1 to: n do: [:i | r at: i put: (self at: n + 1 - i)].
		^r
|
	= other
		self class == other class ifFalse: [^false].
		self size = other size ifFalse: [^false].
		1 to: self size do: [:i | (self at: i) = (other at: i) ifFalse: [^false]].
		^true
|
	swap: i with: j	| t |
		t <- self at: i. self at: i put: (self at: j). self at: j put: t
|
	sort: aBlock	| gap j t |
		gap <- self size // 2.
		[gap > 0] whileTrue: [
			gap + 1 to: self size do: [:i |
				t <- self at: i. j <- i - gap.
				[j > 0 and: [aBlock value: t value: (self at: j)]] whileTrue: [
					self at: j + gap put: (self at: j). j <- j - gap].
				self at: j + gap put: t].
			gap <- gap // 2]
]
Methods String
	, other
		^<26 self (other asString)>
|
	= other
		^<27 self other>
|
	< other
		^<28 self other>
|
	hash
		^<29 self>
|
	asString
		^self
|
	asSymbol
		^<43 self>
|
	asInteger
		^self inject: 0 into: [:n :c | n * 10 + c digitValue]
|
	asUppercase
		^self collect: [:c | c asUppercase]
|
	collect: aBlock	| r |
		r <- String new: self size.
		1 to: self size do: [:i | r at: i put: (aBlock value: (self at: i))].
		^r
|
	words	| list w |
		list <- List new. w <- ''.
		self , ' ' do: [:c | c = $  ifTrue: [w isEmpty ifFalse: [list add: w. w <- '']]
			ifFalse: [w <- w , c]].
		^list
|
	show
		<44 self>
|
	displayString
		^self
|
	printString
		^'''' , self , ''''
|
	execute
		^<45 self>
]
Methods Symbol
	= other
		^self == other
|
	hash
		^<2 self>
|
	asString
		^<46 self>
|
	senders
		<47 self>
|
	printString
		^'#' , self
|
	at: i put: v
		^self error: 'a symbol cannot be changed'
]
Methods Interval
	from: a to: b by: s
		lower <- a. upper <- b. step <- s
|
	do: aBlock	| i |
		i <- lower.
		step > 0
			ifTrue: [[i <= upper] whileTrue: [aBlock value: i. i <- i + step]]
			ifFalse: [[i >= upper] whileTrue: [aBlock value: i. i <- i + step]]
]
Methods Link
	value
		^value
|
	value: x
		value <- x
|
	next
		^next
|
	next: x
		next <- x
]
Methods List
	add: x	| l |
		l <- Link new value: x.
		last isNil ifTrue: [first <- l] ifFalse: [last next: l].
		last <- l
|
	addFirst: x	| l |
		l <- Link new value: x. l next: first.
		last isNil ifTrue: [last <- l].
		first <- l
|
	do: aBlock	| l |
		l <- first.
		[l notNil] whileTrue: [aBlock value: l value. l <- l next]
|
	first
		^first isNil ifTrue: [self error: 'empty'] ifFalse: [first value]
|
	last
		^last isNil ifTrue: [self error: 'empty'] ifFalse: [last value]
|
	isEmpty
		^first isNil
|
	removeFirst	| v |
		v <- self first. first <- first next.
		first isNil ifTrue: [last <- nil].
		^v
|
	remove: x	| l p |
		l <- first.
		[l notNil] whileTrue: [
			l value = x ifTrue: [
				p isNil ifTrue: [first <- l next] ifFalse: [p next: l next].
				last == l ifTrue: [last <- p].
				^x].
			p <- l. l <- l next].
		^self error: 'not in the list'
]
Methods Dictionary
	new
		keys <- Array new: 8. values <- Array new: 8. count <- 0
|
	find: k	| i |
		i <- (k hash bitAnd: keys size - 1) + 1.
		[(keys at: i) isNil or: [(keys at: i) = k]] whileFalse: [
			i <- i = keys size ifTrue: [1] ifFalse: [i + 1]].
		^i
|
	at: k put: v	| i |
		i <- self find: k.
		(keys at: i) isNil ifTrue: [
			count * 4 >= (keys size * 3) ifTrue: [self grow. ^self at: k put: v].
			keys at: i put: k. count <- count + 1].
		values at: i put: v.
		^v
|
	grow	| k v |
		k <- keys. v <- values.
		keys <- Array new: k size * 2. values <- Array new: k size * 2. count <- 0.
		k doWithIndex: [:x :i | x isNil ifFalse: [self at: x put: (v at: i)]]
|
	at: k
		^self at: k ifAbsent: [self error: 'no such key']
|
	at: k ifAbsent: aBlock	| i |
		i <- self find: k.
		^(keys at: i) isNil ifTrue: [aBlock value] ifFalse: [values at: i]
|
	includesKey: k
		^(keys at: (self find: k)) notNil
|
	removeKey: k	| ok ov |
		(self includesKey: k) ifFalse: [^self error: 'no such key'].
		ok <- keys. ov <- values.
		keys <- Array new: ok size. values <- Array new: ok size. count <- 0.
		ok doWithIndex: [:x :i | (x isNil or: [x = k]) ifFalse: [self at: x put: (ov at: i)]]
|
	size
		^count
|
	keysDo: aBlock
		keys do: [:k | k isNil ifFalse: [aBlock value: k]]
|
	do: aBlock
		self keysDo: [:k | aBlock value: (self at: k)]
|
	associationsDo: aBlock
		self keysDo: [:k | aBlock value: k value: (self at: k)]
|
	keys	| s |
		s <- List new. self keysDo: [:k | s add: k]. ^s
|
	printString	| s |
		s <- 'Dictionary ('.
		self associationsDo: [:k :v | s <- s , k printString , '->' , v printString , ' '].
		^s , ')'
]
Methods Set
	add: x
		self at: x put: x
|
	do: aBlock
		self keysDo: aBlock
|
	includes: x
		^self includesKey: x
|
	remove: x
		self removeKey: x
|
	printString
		^self asArray printString
]
Methods Process
	resume
		<55 self>
|
	stop
		<56 self>
|
	yield
		<57>
|
	sleep: tenths
		<58 self tenths>
]
Methods Semaphore
	new
		count <- 0. waiting <- List new
|
	signal
		waiting isEmpty ifTrue: [count <- count + 1] ifFalse: [waiting removeFirst resume]
|
	wait
		count > 0 ifTrue: [count <- count - 1] ifFalse: [waiting add: <59>. <56 <59>>]
|
	critical: aBlock	| v |
		self wait. v <- aBlock value. self signal. ^v
]
Methods Random
	new
		seed <- <60>
|
	next: n
		seed <- <61 seed>. ^seed \\ n + 1
]
