* The library of VMH11's Smalltalk. tools/build_smalltalk.py makes LIBRARY.IM of it, which the ROM reads from the card at power-on.
* It is ours. Its form is that of Tim Budd's Little Smalltalk 3, which is in the public domain, and so are many of its messages' names.
*
* <n a b> is primitive n: a piece of machine code, given a and b. tools/ref_smalltalk.py lists them. A method that ends without ^ answers self.
* <47 page place> is a byte of RAM, and <48 page place byte> puts one there. The places in page 0 and page 254 have their names in codes.asm and smalltalk.asm.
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
Class Env Object
Class Random Object seed
Class Long Integer minus digits
Class File Object name number sec off endSec endOff buf held changed free stop
Class Editor Object class text a z row top side cr mark lo hi whole steps now end on held menu line
Class System Object
Class Terminal Object
Class Window Terminal row column height width title lines blank top line now col reader users
Class Process Object stack next after block window number waits
Class Scheduler Object active all head tail idle home focus windows drawn plain count yields
Class Semaphore Object count head tail
Methods Object
	long
		"my value as a Long. Only a number has one"
		^<30 self>
|
	== other
		^self == other			"(== is done at once and never sent. So this is only for perform:)"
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
		^<7 (self class) (aSymbol asSymbol)>		"(so that a text will do too)"
|
	perform: aSymbol
		^<8 self (aSymbol asSymbol)>
|
	perform: aSymbol with: x
		^<9 self (aSymbol asSymbol) x>
|
	yourself
		"what a row of messages with ; answers at its end, in place of what the last one says"
		^self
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
		self printString show. self class newLine
|
	display
		self displayString show. self class newLine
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
	newLine
		Transcript newLine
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
	subclass: aSymbol with: names	| c |
		"a new class. It is written down in CHANGES.ST too. names is a text, 'name age', or an Array, #(name age)"
		c <- self derive: aSymbol with: names.
		Smalltalk note: (c variables inject: 'Class ' , aSymbol , ' ' , name into: [:t :v | t , ' ' , v]).
		^c
|
	derive: aSymbol with: names	| c list |
		"without a capital its name would be a message's, and a class above itself would never end"
		(aSymbol asSymbol at: 1) isUppercase ifFalse: [^self error: 'the name of a class begins with a capital'].
		c <- self.
		[c notNil] whileTrue: [c name == aSymbol asSymbol ifTrue: [^self error: 'a class cannot be above itself']. c <- c superclass].
		list <- self fields: names.
		^<10 (self class) 5> called: aSymbol asSymbol like: self with: list
|
	fields: names	| list ok |
		list <- (names isKindOf: String) ifTrue: [names words] ifFalse: [names].
		ok <- list isKindOf: Array.
		ok ifTrue: [list do: [:w | (w isKindOf: String) ifFalse: [ok <- false]]].
		ok ifFalse: [^self error: 'the names of its fields are a text: ''name age'''].
		^list collect: [:w | w asSymbol]
|
	called: aSymbol like: aClass with: names
		name <- aSymbol. superNumber <- aClass number. variables <- names.
		instanceSize <- aClass instanceSize + names size.
		number <- <14 self aSymbol aClass>
|
	number
		^number
|
	instanceSize
		^instanceSize
|
	variables
		^variables
|
	allVariables
		^superNumber isNil ifTrue: [#()] ifFalse: [
			variables isNil ifTrue: [self superclass allVariables] ifFalse: [self superclass allVariables , variables]]
|
	compile: aString	| f |
		"a new method, or another one in the place of an old one. Its text goes to the end of CHANGES.ST"
		f <- Smalltalk changes. self compile: aString to: f. f close
|
	compile: aString to: aFile
		"which is CHANGES.ST"
		aFile line: 'Methods ' , name.
		self compile: aString sector: aFile endSec byte: aFile endOff.
		aFile text: aString. aFile line: ']'
|
	compile: aString sector: s byte: o
		"the method is told beforehand where its text is in CHANGES.ST"
		<48 0 27 s>. <48 0 28 o>. <48 0 29 (o // 256 + 6)>.
		<18 self aString>
|
	translate: aString
		"the same without a card. It keeps no text"
		<48 0 29 0>.
		^<18 self aString>
|
	text: aSymbol	| s o w f |
		"a File that stands at the beginning of the text of this method: my own, or the one of a class above me. nil: there is none"
		<7 self (aSymbol asSymbol)> ifFalse: [^nil].
		s <- <47 0 27>. o <- <47 0 28>. w <- <47 0 29>.
		w = 0 ifTrue: [^nil].
		f <- Smalltalk open: (w > 3 ifTrue: ['CHANGES.ST'] ifFalse: ['LIBRARY.IM']).
		(w < 4 and: [(f byte: 31 of: 0) ~= <47 0 31>]) ifTrue: [^self error: 'the library on the card is not the one that is in here'].
		^f sector: s byte: w \\ 2 * 256 + o
|
	show: aSymbol	| f c |
		"the text of a method. The answer is the class that it belongs to"
		f <- self text: aSymbol.
		f isNil ifTrue: [^self error: name , ' has no text of ' , aSymbol].
		c <- <13 (<47 0 26>)>.
		f method showLines.
		^c
|
	edit: aSymbol
		^Processor alone: [Editor new class: self message: aSymbol]
|
	messages	| r h l n |
		"the messages that I have a method for. Page 13 has the low halves of the addresses of the first 256 messages' first methods, and page 14 the high ones. And so on"
		r <- Set new.
		0 to: 3 do: [:p | 0 to: 255 do: [:s |
			l <- <47 (p * 2 + 13) s>. h <- <47 (p * 2 + 14) s>.
			[h = 0] whileFalse: [
				<47 h l> = number ifTrue: [r add: <55 h l>].
				n <- <47 h (l + 1)>. h <- l = 254 ifTrue: [<47 (h + 1) 0>] ifFalse: [<47 h (l + 2)>]. l <- n]]].
		^r sort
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
|
	start
		"the ROM sends this at power-on, when the library is there"
		Smalltalk start
|
	stopped: aText
		"the ROM sends this when something went wrong. aText says what. nil: then it is one of the ROM's own texts, and <47 0 25> and <47 0 24> are its address.
		Nothing is made here if nobody waits for it: memory may be full"
		<47 0 37> = 0 ifTrue: [<48 0 38 0>].		"(whatever the editor for methods did with Ctrl-C: it stops things again)"
		Processor again.
		Trap isNil ifFalse: [Trap value: (aText isNil ifTrue: [Smalltalk said] ifFalse: [aText])].
		Transcript put: 63; put: 32.
		aText isNil ifTrue: [Smalltalk showSaid] ifFalse: [aText show].
		Object newLine.
		Smalltalk trace: <47 254 11>.
		<54>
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
	isUppercase
		^self between: $A and: $Z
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
	asLowercase
		^self isUppercase ifTrue: [(self asInteger + 32) asChar] ifFalse: [self]
|
	show
		self asString show
|
	displayString
		^self asString
|
	printString
		^'$' , self asString
]
* A whole number from -16384 to 16383 is a value, and the ROM adds and so on by itself. If one of the two is no such number, or the answer would not be, it sends the message:
* then these methods are run, and Long does it
Methods Integer
	+ n
		^self long + n
|
	- n
		^self long - n
|
	* n
		^self long * n
|
	// n
		^self long // n
|
	\\ n
		^self long \\ n
|
	/ n
		^self // n
|
	< n
		^self long < n
|
	> n
		^self long > n
|
	<= n
		^self long <= n
|
	>= n
		^self long >= n
|
	= n
		^self == n
|
	long
		^Long new number: self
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
	sqrt	| r n |
		"rounded down. From above: the middle of r and self // r is nearer, as long as it is less"
		r <- self max: 1.
		[(n <- r + (self // r) // 2) < r] whileTrue: [r <- n].
		^self < 1 ifTrue: [0] ifFalse: [r]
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
	copy
		^self			"(it never changes. And its first field is an address and no thing: nobody may look at it)"
|
	inspect
		self print
|
	value
		^self value
|
	value: a
		^self value: a
|
	value: a value: b
		^self value: a value: b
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
	ifError: aBlock	| v t |
		"my value. If something goes wrong it is the value of aBlock, which gets the text that says what"
		t <- self try: [:x | v <- x].
		^t isNil ifTrue: [v] ifFalse: [aBlock value: t]
|
	try: aBlock	| old |
		"aBlock gets my value, and the answer is nil. If something goes wrong the answer is the text that says what. (<48 254 111 0>: the ROM may tell nil of mistakes again)"
		old <- Trap.
		Trap <- [:t | <48 254 111 0>. Trap <- old. ^t].
		aBlock value: self value.
		Trap <- old.
		^nil
|
	fork
		"I am run beside all else, as a process of my own. Forked at the prompt it gets a window, and forked by another process it writes into the window of that one"
		^(Processor process: self wide: false) resume
|
	fork: aString
		"and aString is the name over the window"
		^(Processor process: self wide: false) title: aString; resume
|
	forkWide: aString
		"a window as wide as the screen"
		^(Processor process: self wide: true) title: aString; resume
|
	newProcess
		"the same, but it does not run until somebody sends it resume"
		^Processor process: self wide: false
]
Methods Collection
	at: n	| i |
		"a List has no places: so this goes along it. asArray first is faster for more than a few"
		i <- 0.
		self do: [:x | i <- i + 1. i = n ifTrue: [^x]].
		^self error: 'no such place'
|
	doWithIndex: aBlock	| i |
		i <- 0. self do: [:x | i <- i + 1. aBlock value: x value: i]
|
	print
		"one thing after the other. The whole text at once would have to be made anew for each of them"
		self class name show. ' (' show. self do: [:x | x printString show. ' ' show]. ')' show. self class newLine
|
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
		^<5 self i>
|
	at: i put: v
		^<6 self i v>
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
Methods ByteArray
	copyFrom: a to: b	| r n |
		n <- b - a + 1 max: 0.
		n > 0 ifTrue: [self at: a. self at: b].		"(it is a mistake if there is no such place)"
		r <- ((self isKindOf: String) ifTrue: [String] ifFalse: [ByteArray]) new: n.
		<59 self (a - 1) r 0 n>.
		^r
]
Methods String
	print
		self printString show. self class newLine
|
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
	asInteger	| n |
		"it may begin with a -"
		n <- 0.
		self do: [:c | c == $- ifFalse: [n <- n * 10 + c digitValue]].
		^(self indexOf: $-) = 1 ifTrue: [n negated] ifFalse: [n]
|
	asUppercase
		^self collect: [:c | c asUppercase]
|
	asLowercase
		^self collect: [:c | c asLowercase]
|
	collect: aBlock	| r |
		r <- String new: self size.
		1 to: self size do: [:i | r at: i put: (aBlock value: (self at: i))].
		^r
|
	words	| list i n |
		list <- List new. i <- 0.
		[i < self size] whileTrue: [
			n <- <62 self i 32>.
			n > i ifTrue: [list add: (self copyFrom: i + 1 to: n)].
			i <- n + 1].
		^list asArray
|
	showLines	| i n |
		"a method's text, whose lines end in 13. A tab is four blanks"
		i <- 0.
		[i < self size] whileTrue: [
			n <- <62 self i 13>.
			[i < n and: [(self at: i + 1) asInteger = 9]] whileTrue: ['    ' show. i <- i + 1].
			(self copyFrom: i + 1 to: n) show. Transcript newLine.
			i <- n + 1]
|
	show
		Transcript show: self
|
	showWords	| n |
		"word after word, and on a new line before one would be cut in two"
		n <- 0.
		self words do: [:w |
			n + w size >= Transcript width ifTrue: [Transcript newLine. n <- 0].
			w show. ' ' show. n <- n + w size + 1].
		Transcript newLine
|
	displayString
		^self
|
	printString
		^'''' , self , ''''
]
Methods Symbol
	asSymbol
		^self
|
	= other
		^self == other
|
	hash
		^<2 self>
|
	asString
		^<46 self>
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
	print
		'Dictionary (' show. self associationsDo: [:k :v | k printString show. '->' show. v printString show. ' ' show]. ')' show. self class newLine
|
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
	print
		self asArray print
|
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
Methods Random
	new
		seed <- <60>
|
	next: n
		"1 to n. The low bits of seed come round again very soon (the last one goes 0 1 0 1), so the high ones are put on top of them"
		seed <- <61 seed>. ^((seed bitShift: -7) bitXor: seed) \\ n + 1
]
Methods File
	find: aString
		"Is there a file with this name in the card's folder ST? Then I am at its beginning. The list of files is file 0: 16 sectors of 16 files, each with 16 bytes"
		name <- aString asUppercase. buf <- ByteArray new: 514. changed <- false. free <- nil. sec <- 0. off <- 0.
		number <- 0. <49 buf 0 0 1>. held <- 0.		"(1: and start the card. It may be another one by now)"
		0 to: 15 do: [:s | self hold: s. (self look: s) ifTrue: [^true]].
		endSec <- 0. endOff <- 0.
		^false
|
	look: s	| at |
		"is it one of the 16 files in this sector of the list? free is the first place in it for another. Place 0 is the list's own"
		at <- 0.
		s * 16 to: s * 16 + 15 do: [:n |
			(buf at: at + 1) = 0
				ifTrue: [(free isNil and: [n > 0]) ifTrue: [free <- n]]
				ifFalse: [(n > 0 and: [self isAt: at]) ifTrue: [
					endSec <- (self byte: at + 15) * 128 + ((self byte: at + 14) // 2). endOff <- (self byte: at + 14) \\ 2 * 256 + (self byte: at + 13).
					number <- n. held <- -1. ^true]].
			at <- at + 16].
		^false
|
	isAt: at
		1 to: name size do: [:i | (buf at: at + i) = (name at: i) asInteger ifFalse: [^false]].
		^(self byte: at + name size) = 0
|
	byte: n
		"the byte n of the sector that I hold, from 0 on"
		^buf at: n + 1
|
	byte: n of: s
		self hold: s.
		^self byte: n
|
	hold: s
		held = s ifFalse: [self flush. <49 buf number s 0>. held <- s]
|
	flush
		changed ifTrue: [<49 buf number held 7>. changed <- false]
|
	make
		"from here on I am empty, and I am a new file if there was none"
		number = 0 ifTrue: [
			name size > 12 ifTrue: [^self error: 'a name has 12 characters at the most'].
			free isNil ifTrue: [^self error: 'the folder is full'].
			number <- free. held <- -1].
		endSec <- 0. endOff <- 0
|
	close	| n at |
		"all goes to the card, a 0 behind the last byte, and into the list of files how long I am"
		endSec < 256 ifTrue: [self room. buf at: endOff + 1 put: 0. changed <- true].
		self flush.
		n <- number. number <- 0. held <- -1.
		self hold: n // 16.
		at <- n \\ 16 * 16.
		1 to: 13 do: [:i | buf at: at + i put: (i > name size ifTrue: [0] ifFalse: [name at: i])].
		buf at: at + 14 put: endOff. buf at: at + 15 put: endSec * 2 + (endOff // 256). buf at: at + 16 put: endSec // 128.
		changed <- true. self flush.
		number <- n. held <- -1
|
	room
		"the sector that my end is in. If nothing is in it yet it need not be read"
		endOff = 0 ifTrue: [self flush. held <- endSec] ifFalse: [self hold: endSec]
|
	put: c
		"one more byte at my end: a character or a number"
		endSec > 255 ifTrue: [^self error: name , ' is full'].
		self room.
		buf at: endOff + 1 put: c. changed <- true.
		endOff <- endOff + 1.
		endOff = 512 ifTrue: [endOff <- 0. endSec <- endSec + 1]
|
	put: aString from: a to: b	| i n |
		"its bytes a to b - 1, counted from 0, in as many pieces as there are sectors"
		i <- a.
		[i < b] whileTrue: [
			endSec > 255 ifTrue: [^self error: name , ' is full'].
			self room.
			n <- 512 - endOff min: b - i.
			<59 aString i buf endOff n>. changed <- true.
			i <- i + n. endOff <- endOff + n.
			endOff = 512 ifTrue: [endOff <- 0. endSec <- endSec + 1]]
|
	line: aString
		self put: aString from: 0 to: aString size. self put: 13. self put: 10
|
	text: aString	| i n |
		"a method's text. A line that begins like the end of one gets a blank"
		i <- 0.
		[i < aString size] whileTrue: [
			n <- <62 aString i 13>.
			(i > 0 and: ['|]' includes: (aString at: i + 1)]) ifTrue: [self put: 32].
			self put: aString from: i to: n. self put: 13. self put: 10.
			i <- n + 1]
|
	next	| c |
		"the next character. nil: there is no more"
		(sec = endSec and: [off = endOff]) ifTrue: [^nil].
		self hold: sec.
		c <- (buf at: off + 1) asChar.
		off <- off + 1.
		off = 512 ifTrue: [off <- 0. sec <- sec + 1].
		^c
|
	line	| s p |
		"the next line. nil: there is no more. It ends in 13 and 10, or in 10 alone, as Unix has it"
		p <- self piece. p isNil ifTrue: [^nil].
		s <- p.
		[stop or: [(p <- self piece) isNil]] whileFalse: [s <- s , p].
		(s size > 0 and: [s last asInteger = 13]) ifTrue: [s <- s copyFrom: 1 to: s size - 1].
		^s
|
	piece	| a n end |
		"the next line, or as much of it as this sector has. stop: was that the end of it?"
		(sec = endSec and: [off = endOff]) ifTrue: [^nil].
		self hold: sec.
		end <- sec = endSec ifTrue: [endOff] ifFalse: [512].
		a <- String new: ((n <- <62 buf off 10> min: end) - off).
		<59 buf off a 0 (n - off)>.
		stop <- n < end. stop ifTrue: [n <- n + 1].
		off <- n. n = 512 ifTrue: [off <- 0. sec <- sec + 1].
		^a
|
	method	| s n l |
		"the text of the method that begins here, with a 13 behind each line. It ends at a line that begins with | or ], and stop is that character then. nil: the file has ended"
		s <- String new: 2000. n <- 0.
		[(l <- self line) isNil ifTrue: [stop <- nil. ^s copyFrom: 1 to: n].
		 n > 0 and: [l isEmpty not and: ['|]' includes: l first]]] whileFalse: [
			n + l size > 1999 ifTrue: [^self error: 'a method has 2000 characters at the most'].
			<59 l 0 s n (l size)>. n <- n + l size + 1. s at: n put: 13 asChar].
		stop <- l first.
		^s copyFrom: 1 to: n
|
	stop
		^stop
|
	sector: s byte: o
		sec <- s. off <- o
|
	sec
		^sec
|
	off
		^off
|
	name
		^name
|
	number
		^number
|
	endSec
		^endSec
|
	endOff
		^endOff
|
	end: s byte: o
		endSec <- s. endOff <- o
]
* The keys and the menus are those of the text editor in ROM bank 26: docs/keys.md. What stands in the cell KEYED (page 0, 38) decides over Ctrl-C: 128, and it is a key as any other, for here it copies.
* Else it stops whatever runs. stopped: puts a 0 there again, however the editor ended
Methods Editor
	new
		"the text is in two parts: characters 1 to a stand before the cursor, and z to 2000 behind it. The cursor is in the line row, from 0 on"
		text <- String new: 2000. a <- 0. z <- 2001. row <- 0. top <- 0. side <- 0. cr <- 13 asChar.
		lo <- 0. hi <- 0. steps <- Array new: 64. now <- 0. end <- 0. menu <- 1. line <- 1
|
	class: aClass message: aSymbol	| f |
		class <- aClass.
		f <- class text: aSymbol.
		f isNil ifTrue: [aSymbol asString do: [:c | self insert: c]] ifFalse: [
			f method do: [:c | c asInteger = 9 ifTrue: [4 timesRepeat: [self insert: $ ]] ifFalse: [self insert: c]]. self to: 0].
		<48 0 38 128>. self ready. self show.
		[self place. self key: self getKey] whileFalse: [].
		<48 0 38 0>. self row: 24 column: 1. self esc: '[K'. class newLine.
		^class
|
	size
		^a + 2001 - z
|
	asString	| s |
		s <- String new: self size.
		1 to: self size do: [:i | s at: i put: (text at: (i > a ifTrue: [i - a + z - 1] ifFalse: [i]))].
		^s
|
	insert: c
		z - a < 2 ifTrue: [^self error: 'too long. Make two methods of it'].
		a <- a + 1. text at: a put: c.
		c == cr ifTrue: [row <- row + 1]
|
	left
		a > 0 ifTrue: [z <- z - 1. text at: z put: (text at: a). a <- a - 1. (text at: z) == cr ifTrue: [row <- row - 1]]
|
	right
		z < 2001 ifTrue: [a <- a + 1. text at: a put: (text at: z). z <- z + 1. (text at: a) == cr ifTrue: [row <- row + 1]]
|
	to: n
		"the cursor goes behind character n"
		[a > n and: [a > 0]] whileTrue: [self left].
		[a < n and: [z < 2001]] whileTrue: [self right]
|
	column	| n |
		n <- 0.
		[n < a and: [(text at: a - n) ~~ cr]] whileTrue: [n <- n + 1].
		^n
|
	home
		self to: a - self column
|
	end
		[z < 2001 and: [(text at: z) ~~ cr]] whileTrue: [self right]
|
	up: n	| c |
		"one line up (n is 0), or down (1)"
		c <- self column.
		n = 0 ifTrue: [self home. self left. self home] ifFalse: [self end. z = 2001 ifTrue: [^self]. self right].
		[c > 0 and: [z < 2001 and: [(text at: z) ~~ cr]]] whileTrue: [self right. c <- c - 1]
|
	esc: aString
		"to the terminal: do something with the screen"
		<11 27>. aString show
|
	row: r column: c
		self esc: '['. r asString show. ';' show. c asString show. 'H' show
|
	say: aString
		"the bottom line"
		self row: 24 column: 1. self esc: '[7m'. ' ' show. aString show. 78 - aString size timesRepeat: [<11 32>]. self esc: '[m'
|
	show
		"all of the screen. What is marked stands in text from lo to hi: that is one piece, for the cursor is at one end of it"
		lo <- 0. hi <- 0.
		(mark notNil and: [mark ~= a]) ifTrue: [mark < a ifTrue: [lo <- mark + 1. hi <- a] ifFalse: [lo <- z. hi <- z + mark - a - 1]].
		self drawFrom: self first row: 0
|
	ready
		self say: class name , '   Esc menu'
|
	place	| col |
		"the cursor to where it belongs. If that is not on the screen, another part of the text comes"
		col <- self column.
		(row < top or: [row > (top + 22) or: [col < side or: [col > (side + 78)]]]) ifTrue: [
			row < top ifTrue: [top <- row]. row > (top + 22) ifTrue: [top <- row - 22].
			side <- col < 79 ifTrue: [0] ifFalse: [col - 40].
			self drawFrom: self first row: 0].
		self row: row - top + 1 column: col - side + 1
|
	first	| p r |
		"where in text the first line begins that is on the screen"
		p <- a = 0 ifTrue: [z] ifFalse: [1]. r <- top.
		[r > 0] whileTrue: [(text at: p) == cr ifTrue: [r <- r - 1]. p <- p = a ifTrue: [z] ifFalse: [p + 1]].
		^p
|
	drawFrom: n row: r	| p |
		"the screen from its line r on. n is where in text it begins"
		p <- n.
		r to: 22 do: [:i |
			self row: i + 1 column: 1. p <- self drawFrom: p column: 0.
			p < 2001 ifTrue: [p <- p = a ifTrue: [z] ifFalse: [p + 1]]]
|
	drawFrom: n column: c	| p col e x |
		"the rest of a line, which stands in this column. The answer is where in text it ends"
		p <- n. col <- c. e <- side + 79.
		(p > lo and: [p <= hi]) ifTrue: [self esc: '[7m'].
		[p < 2001 and: [(x <- text at: p) ~~ cr]] whileTrue: [
			p = lo ifTrue: [self esc: '[7m'].
			(col >= side and: [col < e]) ifTrue: [<11 (<21 x>)>].
			p = hi ifTrue: [self esc: '[m'].
			col <- col + 1. p <- p = a ifTrue: [z] ifFalse: [p + 1]].
		hi > 0 ifTrue: [self esc: '[m'].
		self esc: '[K'.
		^p
|
	getKey	| k n |
		"the next key. An arrow comes as 128 and its letter, Delete and the like as 128 and the number. Esc alone is 27: then nothing, or no [ and no O, comes close behind it"
		k <- held. held <- nil. k isNil ifTrue: [k <- <52>].
		k = 27 ifFalse: [^k].
		"a byte that has come is in the ring, or still in the UART: then bit 0 of its line status is 1. The next one takes less than a tenth of a millisecond"
		n <- 0.
		[n < 200 and: [<47 254 30> = <47 254 31> and: [(<47 254 253> bitAnd: 1) = 0]]] whileTrue: [n <- n + 1].
		n = 200 ifTrue: [^27].
		k <- <52>.
		(k = 91 or: [k = 79]) ifFalse: [held <- k. ^27].
		k <- <52>. n <- k.
		[n < 64] whileTrue: [n <- <52>. n < 64 ifTrue: [k <- 0]].
		^k + 128
|
	key: k
		"do what this key says. true: that was the last one"
		(k between: 32 and: 126) ifTrue: [self type: k asChar. ^false].
		(k = 8 or: [k = 127]) ifTrue: [self delete: a - 1. ^false].
		k = 179 ifTrue: [self delete: a. ^false].
		k = 9 ifTrue: [4 timesRepeat: [self type: $ ]. ^false].
		k = 13 ifTrue: [self type: cr. ^false].
		on <- false.
		k > 127 ifTrue: [self move: k. ^false].
		k = 19 ifTrue: [^self keep].
		k = 27 ifTrue: [^self menus].
		self ready. self control: k. self show.
		^false
|
	control: k
		k = 11 ifTrue: [mark <- mark isNil ifTrue: [a] ifFalse: [nil]].
		(k = 3 or: [k = 24]) ifTrue: [self copy: k = 24].
		k = 22 ifTrue: [self paste].
		k = 26 ifTrue: [self again: false]. k = 25 ifTrue: [self again: true].
		k = 20 ifTrue: [self to: 0]. k = 2 ifTrue: [self to: 2000]
|
	move: k
		k = 193 ifTrue: [self up: 0]. k = 194 ifTrue: [self up: 1].
		k = 195 ifTrue: [self right]. k = 196 ifTrue: [self left].
		(k = 200 or: [k = 177]) ifTrue: [self home]. (k = 198 or: [k = 180]) ifTrue: [self end].
		k = 181 ifTrue: [22 timesRepeat: [self up: 0]]. k = 182 ifTrue: [22 timesRepeat: [self up: 1]].
		mark isNil ifFalse: [self show]
|
	type: c
		z - a > 9 ifFalse: [^self tooLong].
		self unmark. self did: c asString at: a came: true.
		on <- c ~~ cr.
		self insert: c. self changed: c
|
	tooLong
		self say: 'Too long. Make two methods of it'
|
	delete: n	| c |
		"the character behind the first n goes, or what is marked"
		mark isNil ifFalse: [self copy: nil. ^self show].
		(n < 0 or: [n = self size]) ifTrue: [^self].
		self to: n. c <- text at: z. z <- z + 1.
		self did: c asString at: n came: false. on <- true.
		self changed: c
|
	unmark
		mark isNil ifFalse: [mark <- nil. self show]
|
	changed: c	| n |
		"c has come or gone here: so this line is drawn from the character before the cursor on. If c is the end of a line, all below it moves too"
		self place.
		c == cr ifTrue: [^self drawFrom: self first row: 0].
		n <- self column.
		n > side ifTrue: [<11 8>. ^self drawFrom: a column: n - 1].
		self drawFrom: z column: n
|
	copy: how	| n s l |
		"what is marked goes into the global Clip, or else this line. how is true: and it goes from the text. nil: it only goes"
		n <- a. l <- mark isNil.
		l ifTrue: [self home. mark <- a. self end. self right].
		mark > a ifTrue: [s <- a. self to: mark. mark <- s].
		s <- text copyFrom: mark + 1 to: a.
		(how isNil or: [s size = 0]) ifFalse: [whole <- l. Clip <- (l and: [s last ~~ cr]) ifTrue: [s , cr asString] ifFalse: [s]].
		(how == false or: [s size = 0]) ifTrue: [self to: n] ifFalse: [
			self did: s at: mark came: false. self take: s at: mark].
		mark <- nil
|
	paste
		"lines go above this one, and all else to the cursor"
		mark <- nil.
		Clip isNil ifTrue: [^self].
		z - a - 9 < Clip size ifTrue: [^self tooLong].
		whole == true ifTrue: [self home].
		self did: Clip at: a came: true. self put: Clip at: a
|
	put: s at: n
		self to: n. s do: [:c | self insert: c]
|
	take: s at: n
		self to: n. z <- z + s size
|
	did: s at: n came: came	| e m |
		"one step more for Ctrl-Z: s came in behind character n, or it went from there. on: the key before this one typed too, and then this can belong to the same step"
		(on == true and: [now > 0]) ifTrue: [
			e <- steps at: now. m <- e at: 1. end <- now.
			(e at: 3) == came ifTrue: [
				(came ifTrue: [m + (e at: 2) size] ifFalse: [m]) = n ifTrue: [^e at: 2 put: (e at: 2) , s].
				(came not and: [n + 1 = m]) ifTrue: [e at: 1 put: n. ^e at: 2 put: s , (e at: 2)]]].
		now = 64 ifTrue: [now <- 48. 1 to: 48 do: [:i | steps at: i put: (steps at: i + 16)]].
		e <- Array new: 3. e at: 1 put: n. e at: 2 put: s. e at: 3 put: came.
		now <- now + 1. end <- now. steps at: now put: e
|
	again: next	| e |
		"take the last step back, or do the next one again"
		mark <- nil.
		now = (next ifTrue: [end] ifFalse: [0]) ifTrue: [^self].
		next ifTrue: [now <- now + 1].
		e <- steps at: now.
		next ifFalse: [now <- now - 1].
		(e at: 3) == next ifTrue: [self put: (e at: 2) at: (e at: 1)] ifFalse: [self take: (e at: 2) at: (e at: 1)]
|
	keep	| t |
		"true if it could be compiled. If not, the cursor goes to where the compiler was: its cells SRC and TXT say that"
		[class compile: self asString] ifError: [:x | t <- x].
		t isNil ifTrue: [^true].
		self to: (<47 254 33> - <47 254 68> * 256 + <47 254 32> - <47 254 67> - 1).
		mark <- nil. self show. self say: t.
		^false
|
	words: n
		"a menu: its name, and its lines. A line is the letter, the words, and the key that does the same. It ends in a blank if there is none"
		n = 1 ifTrue: [^#('File' 'SSave, and leave^S' 'LLeave it as it was  ')].
		n = 2 ifTrue: [^#('Edit' 'UUndo^Z' 'RRedo^Y' 'XCut^X' 'CCopy^C' 'VPaste^V' 'KMark from here^K')].
		^#('Search' 'TTop^T' 'BBottom^B')
|
	menus	| k |
		"the menus, until a line is chosen, or Esc. Then as for key:"
		self say: 'The letter of a menu, and then of a line. Or arrows, and Enter.  Esc: back'.
		self row: 1 column: 1. self esc: '[K'.
		[self box. k <- self getKey. k = 27] whileFalse: [
			k <- self inMenu: k.
			k isNil ifFalse: [self ready. self show. ^k < 0 or: [self key: k]]].
		on <- false. self ready. self show.
		^false
|
	inMenu: k	| w n |
		"a key while they are open. The answer is the key that does what was chosen, below 0 if there is none, and nil if nothing was. on: a letter means a line, and not a menu"
		w <- self words: menu.
		k = 13 ifTrue: [^self code: (w at: line + 1)].
		(k between: 32 and: 126) ifTrue: [
			n <- on ifTrue: [0] ifFalse: [self menu: k asChar asUppercase].
			n > 0 ifTrue: [on <- true. ^self open: n].
			2 to: w size do: [:i | (w at: i) first == k asChar asUppercase ifTrue: [line <- i - 1. ^self code: (w at: i)]].
			^nil].
		(k = 8 or: [k = 9 or: [k = 179 or: [k = 127 or: [k = 128]]]]) ifTrue: [^nil].
		(k between: 193 and: 196) ifFalse: [^k].
		on <- true.
		k = 193 ifTrue: [line <- line - 1 max: 1]. k = 194 ifTrue: [line <- line + 1 min: w size - 1].
		k = 195 ifTrue: [self open: menu \\ 3 + 1]. k = 196 ifTrue: [self open: menu + 1 \\ 3 + 1].
		^nil
|
	code: s
		^(s at: s size) asInteger - 64
|
	open: n
		n = menu ifFalse: [menu <- n. self drawFrom: self first row: 0. self row: 1 column: 1. self esc: '[K'].
		line <- 1.
		^nil
|
	menu: c
		"which menu begins with this letter? 0: none"
		1 to: 3 do: [:i | (self words: i) first first == c ifTrue: [^i]].
		^0
|
	box	| c at w |
		"the menus' names in the top line, and the lines of the one that is open"
		c <- 1.
		self row: 1 column: 1.
		1 to: 3 do: [:i |
			w <- (self words: i) first.
			i = menu ifTrue: [at <- c. self esc: '[7m'].
			' ' show. w show. ' ' show. self esc: '[m'. ' ' show.
			c <- c + w size + 3].
		w <- self words: menu.
		2 to: w size do: [:i | self row: i column: at. self line: (w at: i) dark: i - 1 ~= line].
		self row: line + 1 column: at + 1
|
	line: s dark: dark	| n |
		n <- s size.
		dark ifTrue: [self esc: '[7m'].
		' ' show. s first show. '  ' show. (s copyFrom: 2 to: n - 2) show.
		24 - n timesRepeat: [<11 32>].
		(s copyFrom: n - 1 to: n) show. ' ' show. self esc: '[m'
]
Methods Terminal
	show: aString
		<44 aString>
|
	put: n
		"one character, by its number"
		<11 n>
|
	newLine
		<11 13>. <11 10>
|
	back
		<11 8>
|
	height
		^24
|
	width
		"one less than there is: behind the last one a terminal may begin a new line by itself"
		^79
|
	row: r column: c
		"what is shown next begins there. Row 1 is the top"
		self goRow: r column: c
|
	goRow: r column: c
		"no loop is in here: so no other process can come between"
		<11 27>. <11 91>. <11 (r // 10 + 48)>. <11 (r \\ 10 + 48)>. <11 59>. <11 (c // 10 + 48)>. <11 (c \\ 10 + 48)>. <11 72>
|
	clear
		<11 27>. <44 '[2J'>. self goRow: 1 column: 1
|
	key
		"the next key, as a number. It waits for it"
		^<52>
|
	hasKey
		"was one pressed that nobody has taken yet?"
		^<47 254 30> ~= <47 254 31>
|
	mark
|
	unmark
|
	ask: aString	| s n k |
		"aString is shown, and the answer is the line that is typed then"
		self show: aString. s <- String new: 200. n <- 0.
		[self mark. k <- self key. self unmark. k = 13] whileFalse: [
			k = 3 ifTrue: [self error: 'stopped'].
			((k = 8 or: [k = 127]) and: [n > 0]) ifTrue: [n <- n - 1. self back. self put: 32. self back].
			((k between: 32 and: 126) and: [n < 200]) ifTrue: [n <- n + 1. s at: n put: k asChar. self put: k]].
		self newLine.
		^s copyFrom: 1 to: n
]
* A window is a part of the screen, with a title above it. It keeps its text, so that it can be drawn again. The global Cursor is the window that wrote last: if that
* was another one, the terminal's cursor has to be brought back first. Processes change only at the end of a loop's turn. So what has no loop in it is never interrupted
Methods Window
	row: r column: c height: h width: w
		row <- r. column <- c. height <- h. width <- w. users <- 0. title <- ''.
		blank <- String new: w. 1 to: w do: [:i | blank at: i put: $ ].
		self blank
|
	blank
		lines <- Array new: height. 1 to: height do: [:i | lines at: i put: <46 blank>].
		top <- 1. self row: 1 column: 1
|
	height
		^height
|
	width
		^width
|
	reader
		^reader
|
	users
		^users
|
	title
		^title
|
	title: aString
		title <- aString. self drawTitle
|
	enter
		users <- users + 1
|
	leave
		"a process that wrote here has ended"
		users <- users - 1.
		users = 0 ifTrue: [reader <- nil. self title: title , ' (ended)']
|
	row: r column: c
		line <- r. col <- c - 1. now <- self line: r. Cursor <- nil
|
	line: i
		"the text of line i of the window. They go round: the first one is number top"
		^lines at: top + i - 2 \\ height + 1
|
	clear
		self blank. self draw
|
	draw
		self drawTitle. self drawLines
|
	drawLines
		1 to: height do: [:i | Cursor <- nil. self goRow: row + i - 1 column: column. <44 (self line: i)>]
|
	drawTitle	| s c |
		s <- String new: width. c <- '- ' , title , ' '.
		1 to: width do: [:i | s at: i put: (i > c size ifTrue: [$-] ifFalse: [c at: i])].
		Cursor <- nil. self goRow: row - 1 column: column.
		self == Processor focus ifTrue: [<11 27>. <44 '[7m'>].
		<44 s>. <11 27>. <44 '[0m'>
|
	put: n
		col = width ifTrue: [self newLine].
		Cursor == self ifFalse: [self goRow: row + line - 1 column: column + col. Cursor <- self].
		col <- col + 1. now at: col put: <22 n>. <11 n>
|
	show: aString	| n |
		"in one piece. Cell 17 is how many turns of loops are left until another process comes: if they are too few the others go first. (Not while nil is told of a mistake: cell 111)"
		n <- aString size + 20 min: 255.
		(<47 254 17> < n and: [<47 254 111> = 0]) ifTrue: [Processor turn. <48 254 17 n>].
		1 to: aString size do: [:i | self put: <21 (aString at: i)>]
|
	back
		Cursor <- nil.
		col = 0 ifTrue: [line <- line - 1. col <- width. now <- self line: line].
		col <- col - 1
|
	newLine
		Cursor <- nil. col <- 0.
		line < height ifTrue: [line <- line + 1. now <- self line: line] ifFalse: [self scroll]
|
	scroll
		"all goes up by one line. (While nil is told of a mistake, cell 111, nothing new is made here, not even a text: memory may be full.) A terminal can take a whole line out and put an empty one in. A window that is not as wide as the screen has to be drawn again"
		top <- top \\ height + 1. now <- self line: height.
		<47 254 111> = 0 ifTrue: [now <- <46 blank>. lines at: top + height - 2 \\ height + 1 put: now] ifFalse: [1 to: width do: [:i | now at: i put: $ ]].
		width < 79 ifTrue: [^self drawLines].
		self goRow: row column: 1. <11 27>. <11 91>. <11 77>. self goRow: row + height - 1 column: 1. <11 27>. <11 91>. <11 76>
|
	hasKey
		^self == Processor focus and: [<47 254 30> ~= <47 254 31>]
|
	key
		"keys are for one window only, the one whose title is bright"
		[self hasKey] whileFalse: [reader <- Processor active. Processor sleep].
		reader <- nil.
		^<52>
|
	mark
		self put: 95. self back
|
	unmark
		self put: 32. self back
]
* The first two fields are known to the ROM's collector. stack is nil while the process runs, and before it has begun. next: all of them hang together
Methods Process
	block: aBlock window: aWindow number: n
		block <- aBlock. window <- aWindow. number <- n. waits <- true. window enter
|
	next
		^next
|
	next: aProcess
		next <- aProcess
|
	after
		^after
|
	after: aProcess
		"the one behind me in the queue that I stand in"
		after <- aProcess
|
	window
		^window
|
	number
		^number
|
	waits
		^waits
|
	waits: aBoolean
		waits <- aBoolean
|
	title: aString
		window title: aString
|
	anew
		stack <- nil
|
	ended
		window leave. window <- nil. stack <- nil
|
	run
		"the ROM sends this when it is my turn for the first time. When it is done, Processor gets ended"
		Processor goes: self. Trap <- nil.
		block isNil ifTrue: [self prompt] ifFalse: [block value]
|
	prompt	| s |
		[true] whileTrue: [s <- window ask: '> '. <58 s> print]
|
	resume
		Processor wake: self
|
	suspend
		Processor suspend: self
|
	terminate
		Processor end: self
|
	printString
		window isNil ifTrue: [^'a Process that has ended'].
		^number printString , '  ' , window title , (waits ifTrue: ['  waits'] ifFalse: ['  runs'])
]
* Processor is the one object of this class. all: the processes, and home, the one of the prompt, is always the first. head to tail: those that could go on, in a queue.
* The one that runs, active, is not in it. idle: active waits too, and only turns round until somebody comes into the queue.
* Byte 37 of page 0 is 1 when there are several processes: then the ROM sends turn at the end of every so many turns of loops. With 0 nobody else comes. Byte 38 says that there were keys
Methods Scheduler
	active
		^active
|
	focus
		^focus
|
	drawn: aBoolean
		drawn <- aBoolean
|
	open
		"the first process beside the prompt is about to be made. The screen is divided"
		windows <- Array new: 5. plain <- Transcript. count <- 1. yields <- 0. idle <- false. head <- nil.
		focus <- windows at: 1 put: (Window new row: 18 column: 1 height: 7 width: 79).
		home <- Process new block: nil window: focus number: 1. home waits: false.
		active <- home. Transcript <- focus. focus title: 'prompt.  Ctrl-O: another window.  Ctrl-C: stop'.
		self draw. all <- home. <48 0 38 0>. <48 0 37 1>
|
	draw
		<11 27>. <44 '[2J'>. <11 27>. <44 '[?25l'>.
		windows do: [:w | w isNil ifFalse: [w draw]].
		drawn <- true
|
	close
		"all processes end, and the whole screen is the prompt's again"
		all isNil ifTrue: [^self].
		<48 0 37 0>. all <- nil. head <- nil. home <- nil. active <- nil. windows <- nil. focus <- nil. Transcript <- plain.
		<11 27>. <44 '[?25h'>. plain goRow: 24 column: 1. plain newLine.
		<54>
|
	alone: aBlock	| v |
		"aBlock has the whole screen, and the other processes stand still"
		all isNil ifTrue: [^aBlock value].
		<48 0 37 0>. Transcript <- plain. <11 27>. <44 '[?25h'>.
		v <- aBlock value.
		self again.
		^v
|
	again
		(all notNil and: [<47 0 37> = 0]) ifTrue: [Transcript <- active window. self draw. <48 0 37 1>]
|
	process: aBlock wide: wide	| p w |
		all isNil ifTrue: [self open].
		<48 0 37 0>.
		w <- active == home ifTrue: [self window: wide] ifFalse: [active window].
		count <- count + 1.
		p <- Process new block: aBlock window: w number: count.
		(w == active window) ifFalse: [w title: 'process ' , count printString].
		p next: home next. home next: p.
		<48 0 37 1>.
		^p
|
	window: wide	| i |
		"a new window. If there is no place left the place of one whose processes have ended, and if there is none either, the prompt's"
		#(false true) do: [:old |
			i <- 2.
			[i < 6] whileTrue: [
				(self free: i wide: wide old: old) ifTrue: [^self window: i wide: wide].
				i <- i + 1]].
		^home window
|
	free: i wide: wide old: old
		wide ifFalse: [^self free: i old: old].
		^i \\ 2 = 0 and: [(self free: i old: old) and: [self free: i + 1 old: old]]
|
	free: i old: old	| w |
		w <- windows at: i.
		^w isNil or: [old and: [w users = 0]]
|
	window: i wide: wide	| w old |
		w <- Window new row: i // 2 * 8 - 6 column: i \\ 2 * 40 + 1 height: 7 width: (wide ifTrue: [79] ifFalse: [39]).
		old <- windows at: i.
		old isNil ifFalse: [2 to: 5 do: [:k | (windows at: k) == old ifTrue: [windows at: k put: nil]]].
		windows at: i put: w. wide ifTrue: [windows at: i + 1 put: w].
		old isNil ifFalse: [self draw].
		^w
|
	turn
		"the ROM sends this. The one that runs goes to the end of the queue, and the first one goes on"
		<47 0 38> = 0 ifFalse: [self keys].
		idle ifFalse: [self change]
|
	yield
		"the active one gives its place away. The ROM looks at the keyboard at the end of many turns of loops, and who does this has few of them.
		So every eighth time cell 17 says that the next turn is the last of them"
		yields <- yields + 1.
		yields > 7 ifTrue: [yields <- 0. <48 254 17 1>].
		self change
|
	change
		head isNil ifFalse: [self add: active. self go]
|
	add: p
		p after: nil.
		head isNil ifTrue: [head <- p] ifFalse: [tail after: p].
		tail <- p
|
	go	| old trap |
		"the first one of the queue goes on. <50>: old stands still, and it is here that it goes on later"
		old <- active. trap <- Trap.
		head == old ifFalse: [<50 old head>].
		self goes: old.
		Trap <- trap
|
	goes: p
		active <- p. head <- p after. Transcript <- p window
|
	rest
		idle <- true. [head isNil] whileTrue: [nil]. idle <- false. self go
|
	sleep
		"the active one waits until somebody wakes it"
		active waits: true. self rest
|
	wake: p
		(p window notNil and: [p waits]) ifTrue: [p waits: false. self add: p]
|
	suspend: p
		p == active ifTrue: [^self sleep].
		p waits ifFalse: [self unqueue: p. p waits: true]
|
	unqueue: p	| q |
		<48 0 37 0>.
		head == p ifTrue: [head <- p after] ifFalse: [
			q <- head.
			[q isNil] whileFalse: [
				q after == p ifTrue: [q after: p after. tail == p ifTrue: [tail <- q]].
				q <- q after]].
		<48 0 37 1>
|
	ended
		"the ROM sends this when the active one has come to its end, or was stopped. The prompt begins again then, and any other is no more.
		After the power-on of an image that was saved with processes in it this comes too, and the screen is empty"
		idle <- false.
		drawn ifFalse: [self draw].
		active == home ifTrue: [home waits: false. self add: home] ifFalse: [active isNil ifFalse: [self forget: active]].
		active <- nil.
		self rest
|
	forget: p	| q |
		self unqueue: p.
		<48 0 37 0>.
		q <- home. [q next == p] whileFalse: [q <- q next]. q next: p next.
		q <- p window. p ended.
		(q == focus and: [q users = 0]) ifTrue: [self focus: home window].
		<48 0 37 1>
|
	end: p
		p == active ifTrue: [<54>].
		p == home ifTrue: [p anew. self wake: p] ifFalse: [p window isNil ifFalse: [self forget: p]]
|
	stop: n	| p |
		"the process with this number"
		p <- all.
		[p isNil] whileFalse: [p number = n ifTrue: [^self end: p]. p <- p next].
		^self error: 'no such process'
|
	join
		"wait until all the others have ended"
		[home next isNil] whileFalse: [self yield]
|
	keys	| k |
		"what POLL in the ROM has put there: Ctrl-C, Ctrl-O, or 1 for any other key"
		k <- <47 0 38>. <48 0 38 0>.
		k = 1 ifTrue: [self wakeReader].
		k = 15 ifTrue: [<48 0 37 0>. self other. <48 0 37 1>].
		k = 3 ifTrue: [self stopAll: focus]
|
	wakeReader	| p |
		"who waits for a key goes on before all others. So one can type while many things run"
		p <- focus reader.
		(p notNil and: [p waits]) ifTrue: [
			p waits: false. p after: head.
			head isNil ifTrue: [tail <- p].
			head <- p]
|
	stopAll: w	| p n mine |
		p <- all. mine <- false.
		w show: ' stopped'. w newLine.
		[p isNil] whileFalse: [
			n <- p next.
			p window == w ifTrue: [p == active ifTrue: [mine <- true] ifFalse: [self end: p]].
			p <- n].
		mine ifTrue: [<54>]
|
	other	| i w |
		i <- windows indexOf: focus.
		[i <- i \\ 5 + 1. w <- windows at: i. w isNil or: [w users = 0 or: [w == focus and: [i > 1]]]] whileTrue: [].
		self focus: w
|
	focus: w	| old |
		old <- focus. focus <- w. old drawTitle. w drawTitle. self wakeReader
|
	print	| p |
		all isNil ifTrue: [^super print].
		p <- all. [p isNil] whileFalse: [p print. p <- p next]
|
	printString
		^'Processor'
]
* There are so many of something. Who wants one waits for it, and takes no time while it waits
Methods Semaphore
	new
		count <- 0
|
	count: n
		count <- n
|
	signal	| p |
		"there is one more, or the first that waits gets it. (One without a window was stopped while it stood in the queue)"
		head isNil ifTrue: [count <- count + 1. ^self].
		p <- head. head <- p after.
		p window isNil ifTrue: [self signal] ifFalse: [Processor wake: p]
|
	wait	| p |
		count > 0 ifTrue: [count <- count - 1. ^self].
		p <- Processor active.
		p isNil ifTrue: [^self error: 'nobody is there who could signal this'].
		p after: nil.
		head isNil ifTrue: [head <- p] ifFalse: [tail after: p].
		tail <- p. Processor sleep
|
	critical: aBlock	| v |
		"the value of aBlock, and nobody else is in there at the same time"
		self wait. v <- aBlock value. self signal.
		^v
]
Methods System
	printString
		^'Smalltalk'
|
	open: aString	| f |
		f <- File new.
		(f find: aString) ifFalse: [^self error: aString , ' is not on the card'].
		^f
|
	changes	| f |
		"the text of all that is made here. It only grows"
		f <- File new.
		(f find: 'CHANGES.ST') ifFalse: [f make].
		^f
|
	note: aString	| f |
		f <- self changes. f line: aString. f close
|
	start	| f |
		"at power-on: is there an image to go on with? Ctrl-C now, and it is the library alone"
		f <- File new.
		((f find: 'IMAGE.TXT') and: [f endOff > 0]) ifTrue: [self load: f line]
|
	save: aString	| f n m |
		"all of memory goes to the card, and it is there again at the next power-on. <51> puts memory in order: what lies behind the address in <47 0 17> is free from then on.
		So what is made here before that is saved too, and is garbage in there. A page goes to the card with its number.
		Byte 37 is in the first two pages, and has to be saved as it is. Then no other process may run until the last page is written"
		f <- File new. f find: aString , '.IM'. f make.
		<51>.
		n <- <47 0 17> // 2.
		m <- <47 0 37>. Processor drawn: false.
		<49 0 (f number) 0 7>. <48 0 37 0>.
		1 to: n do: [:s | <49 (s * 2) (f number) s 7>].
		<48 0 37 m>. Processor drawn: true.
		f end: n + 1 byte: 0. f close.
		self next: f name.
		^f name
|
	library
		"the next power-on begins with the library alone"
		self next: ''
|
	next: aString	| f |
		"the image that the next power-on begins with. A text with nothing in it: the library"
		f <- File new. f find: 'IMAGE.TXT'. f make.
		aString size > 0 ifTrue: [f line: aString].
		f close
|
	load: aString	| f |
		"memory is as it was when this image was saved. All that is in it now is gone. Byte 30 says what kind of ROM an image needs"
		f <- self open: aString.
		aString show. ' ' show.
		(f byte: 30 of: 0) = <47 0 30> ifFalse: [^self error: 'was saved with an older ROM. Try: Smalltalk read: ''CHANGES.ST'''].
		Object newLine.
		<57 (f number)>
|
	read: aString	| f l w c own g |
		"a file with classes and methods, in the form of LIBRARY.ST. If it is CHANGES.ST, its methods' texts are there already"
		f <- self open: aString. own <- f name = 'CHANGES.ST'.
		[(l <- f line) isNil] whileFalse: [
			w <- (l isEmpty not and: ['CM' includes: l first]) ifTrue: [l words] ifFalse: [#()].
			(w size > 2 and: [(w at: 1) = 'Class']) ifTrue: [self readClass: w own: own].
			(w size = 2 and: [(w at: 1) = 'Methods']) ifTrue: [
				c <- <56 ((w at: 2) asSymbol)>. g <- own ifFalse: [self changes].
				[self readMethod: f in: c to: g] whileFalse: [].
				own ifFalse: [g close]]]
|
	readClass: w own: own	| names c |
		names <- ''.
		4 to: w size do: [:i | names <- names , (w at: i) , ' '].
		c <- <56 ((w at: 3) asSymbol)>.
		own ifTrue: [c derive: (w at: 2) asSymbol with: names] ifFalse: [c subclass: (w at: 2) asSymbol with: names]
|
	readMethod: f in: aClass to: g	| s t o |
		"true: that was the last one of these. A mistake is shown, and the next one is read. g is CHANGES.ST, or nil if that is what is read"
		t <- f sec. o <- f off. s <- f method.
		g isNil ifFalse: [t <- g endSec. o <- g endOff].
		[g isNil ifTrue: [aClass compile: s sector: t byte: o] ifFalse: [aClass compile: s to: g]]
			ifError: [:x | aClass print. ' ' show. s print. x show. Object newLine. g isNil ifFalse: [g end: t byte: o]].
		^f stop ~~ $|
|
	said	| s h l n c |
		"the ROM's text of what went wrong"
		s <- String new: 80. n <- 0. h <- <47 0 25>. l <- <47 0 24>.
		[(c <- <47 h l>) = 0] whileFalse: [n <- n + 1. s at: n put: c. l <- l + 1. l = 256 ifTrue: [l <- 0. h <- h + 1]].
		^s copyFrom: 1 to: n
|
	showSaid	| h l c |
		h <- <47 0 25>. l <- <47 0 24>.
		[(c <- <47 h l>) = 0] whileFalse: [Transcript put: c. l <- l + 1. l = 256 ifTrue: [l <- 0. h <- h + 1]]
|
	trace: frame	| f n m |
		"the methods that were under way, the last one first. A frame is two words of the stack, whose low halves are in page 1 and the high ones in page 2: where its method was called from,
		and the caller's frame. An address in page 0 is the end of a line, or (34) the rest of the stack is in memory"
		f <- frame. n <- 0.
		[<47 2 f> > 0 and: [n < 10]] whileTrue: [
			m <- <55 (<47 2 f>) (<47 1 f>)>.
			<13 (<47 0 26>)> == Process ifTrue: [^self].
			(m isNil or: [m == #error: or: [m == #doesNotUnderstand:]]) ifFalse: [
				Transcript put: 32; put: 32. <13 (<47 0 26>)> name show. Transcript put: 32. m show. Object newLine. n <- n + 1].
			f <- <47 1 (f + 1)>].
		(n = 10 or: [<47 1 f> = 34]) ifTrue: [Transcript put: 32; put: 32; put: 46; put: 46; put: 46; newLine]
]
* A number of any length. digits is a ByteArray of numbers from 0 to 99, the lowest first: two decimal digits in each. An answer that has room in a value becomes one: see small
Methods Long
	minus: aBoolean digits: aByteArray	| n |
		"zeros at the top go"
		minus <- aBoolean. n <- aByteArray size.
		[n > 0 and: [(aByteArray at: n) = 0]] whileTrue: [n <- n - 1].
		digits <- n = aByteArray size ifTrue: [aByteArray] ifFalse: [aByteArray copyFrom: 1 to: n]
|
	number: aNumber	| n d |
		"what is left when a number is divided by -100 has a minus too. So nothing here is above 16383"
		d <- ByteArray new: 3. n <- aNumber.
		n < 0 ifTrue: [d at: 1 put: 0 - (n \\ -100). n <- n // -100] ifFalse: [d at: 1 put: n \\ 100. n <- n // 100].
		d at: 2 put: n \\ 100. d at: 3 put: n // 100.
		self minus: aNumber < 0 digits: d
|
	small	| n |
		"myself as a value, if there is room for me in one"
		digits size > 3 ifTrue: [^self].
		n <- 0.
		digits size = 3 ifTrue: [(digits at: 3) > 1 ifTrue: [^self]. n <- 100].
		digits size > 1 ifTrue: [n <- n + (digits at: 2)].
		n > 163 ifTrue: [^self].
		digits size > 0 ifTrue: [
			(n = 163 and: [(digits at: 1) > 83]) ifTrue: [^(minus and: [(digits at: 1) = 84]) ifTrue: [-16383 - 1] ifFalse: [self]].
			n <- n * 100 + (digits at: 1)].
		^minus ifTrue: [0 - n] ifFalse: [n]
|
	long
		^self
|
	minus
		^minus
|
	digits
		^digits
|
	flip
		"with the other sign, and still a Long"
		^Long new minus: minus not digits: digits
|
	negated
		^self flip small
|
	sign
		^minus ifTrue: [-1] ifFalse: [1]
|
	+ n	| m |
		m <- n long.
		minus == m minus ifTrue: [^(Long new minus: minus digits: (self plus: m)) small].
		^((self isBelow: m)
			ifTrue: [Long new minus: m minus digits: (m less: self)]
			ifFalse: [Long new minus: minus digits: (self less: m)]) small
|
	- n
		^self + n long flip
|
	* n	| m b r c d |
		m <- n long. b <- m digits.
		r <- ByteArray new: digits size + b size.
		1 to: digits size do: [:i |
			d <- digits at: i. c <- 0.
			1 to: b size do: [:j |
				c <- d * (b at: j) + (r at: i + j - 1) + c.
				r at: i + j - 1 put: c \\ 100. c <- c // 100].
			r at: i + b size put: c].
		^(Long new minus: minus ~~ m minus digits: r) small
|
	// n	| m q |
		"rounded down, as with small numbers"
		m <- n long. m digits size = 0 ifTrue: [^1 // 0].
		q <- Long new.
		(self by: m digits into: q) ifTrue: [minus == m minus ifFalse: [^q negated - 1]].
		^minus == m minus ifTrue: [q small] ifFalse: [q negated]
|
	\\ n
		^self - (self // n * n)
|
	< n
		^(self - n) sign = -1
|
	> n
		^(self - n) sign = 1
|
	<= n
		^(self - n) sign < 1
|
	>= n
		^(self - n) sign > -1
|
	= n
		^(n isMemberOf: Long) and: [minus == n minus and: [digits = n digits]]
|
	hash
		^(digits at: 1) * 100 + (digits at: 2)
|
	isBelow: m	| b |
		"without the signs"
		b <- m digits.
		digits size = b size ifFalse: [^digits size < b size].
		digits size to: 1 by: -1 do: [:i | (digits at: i) = (b at: i) ifFalse: [^(digits at: i) < (b at: i)]].
		^false
|
	plus: m	| b r c |
		"the digits of the sum, without the signs"
		b <- m digits. b size > digits size ifTrue: [^m plus: self].
		r <- ByteArray new: digits size + 1. c <- 0.
		1 to: digits size do: [:i |
			c <- c + (digits at: i). i > b size ifFalse: [c <- c + (b at: i)].
			c < 100 ifTrue: [r at: i put: c. c <- 0] ifFalse: [r at: i put: c - 100. c <- 1]].
		r at: r size put: c.
		^r
|
	less: m	| b r c |
		"the digits of what is left when m is taken away, without the signs. m is not above me"
		b <- m digits. r <- ByteArray new: digits size. c <- 0.
		1 to: digits size do: [:i |
			c <- (digits at: i) - c. i > b size ifFalse: [c <- c - (b at: i)].
			c < 0 ifTrue: [r at: i put: c + 100. c <- 1] ifFalse: [r at: i put: c. c <- 0]].
		^r
|
	by: b into: aLong	| a q n e |
		"aLong becomes how many times b goes into me, without the signs. true: something is left. As on paper: from the top, one digit q of the answer after the other.
		How often b goes in is guessed from its first digit and one more. That is too little or just right, so it is done again for what is left"
		n <- b size. a <- ByteArray new: digits size + 1.
		1 to: digits size do: [:i | a at: i put: (digits at: i)].
		q <- ByteArray new: (digits size - n + 1 max: 0).
		q size to: 1 by: -1 do: [:i |
			[(e <- self times: b in: a from: i) > 0] whileTrue: [
				self take: b times: e from: a at: i.
				q at: i put: (q at: i) + e]].
		aLong minus: false digits: q.
		a do: [:x | x > 0 ifTrue: [^true]].
		^false
|
	times: b in: a from: i	| n t |
		n <- b size.
		t <- (a at: i + n) * 100 + (a at: i + n - 1).
		n = 1 ifTrue: [^t // (b at: 1)].
		t <- t // ((b at: n) + 1). t > 0 ifTrue: [^t].
		n to: 1 by: -1 do: [:j | (a at: i + j - 1) = (b at: j) ifFalse: [^(a at: i + j - 1) < (b at: j) ifTrue: [0] ifFalse: [1]]].
		^1
|
	take: b times: e from: a at: i	| c x |
		c <- 0.
		1 to: b size do: [:j |
			x <- (a at: i + j - 1) - (e * (b at: j)) - c.
			c <- x < 0 ifTrue: [99 - x // 100] ifFalse: [0].
			a at: i + j - 1 put: x + (c * 100)].
		a at: i + b size put: (a at: i + b size) - c
|
	asString	| s n |
		n <- digits size. s <- (digits at: n) asString.
		minus ifTrue: [s <- '-' , s].
		n - 1 to: 1 by: -1 do: [:i | (digits at: i) < 10 ifTrue: [s <- s , '0']. s <- s , (digits at: i) asString].
		^s
|
	radix: b	| s n |
		n <- self abs. s <- ''.
		[n = 0] whileFalse: [s <- (n \\ b radix: b) , s. n <- n // b].
		^minus ifTrue: ['-' , s] ifFalse: [s]
]
