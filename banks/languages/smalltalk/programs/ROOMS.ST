* The lighthouse. A small adventure that you can build on while you play it. Written for VMH11, 2026.
*
*     house := Adventure new
*     house play
*
* Say what you want to do in one or two words: north, or n, look, take fish, give fish, what (what you carry), quit. house play goes on again.
*
* THE HOUSE IS NOT FINISHED, AND IT IS YOURS. While you play you may say
*     dig up the attic                  there is a room above now, and a way back
*     describe It is full of kites.     what the room that you are in looks like
*     make kite A red one.              there is a kite here now
*
* Or play in a window, and build from the prompt below it. Ctrl-O gives the keys to the one or the other:
*     [house play] forkWide: 'lighthouse'
*     house here add: (Thing new name: 'bell' text: 'It is made of brass.')
*     (house here at: 'bell') on: 'ring' do: [:game | game say: 'Ding!']
*     Adventure compile: 'dosing self say: ''La la la.'''
* The last one makes a new word of the game: sing. All its words are methods whose name begins with do.
* Smalltalk save: 'HOUSE' keeps all of it, and where you are.
Class Room Object name text exits things dark
Class Thing Object name text long fixed actions
Class Adventure Object room bag line words over light
Methods Room
	name: aString text: other
		name <- aString. text <- other. exits <- Dictionary new. things <- List new. dark <- false
|
	name
		^name
|
	text
		^text
|
	text: aString
		text <- aString
|
	dark
		^dark
|
	dark: aBoolean
		dark <- aBoolean
|
	exits
		^exits
|
	things
		^things
|
	add: aThing
		things add: aThing. ^aThing
|
	remove: aThing
		things remove: aThing
|
	at: aString
		"the thing with this name, or nil"
		^things detect: [:t | t name = aString] ifNone: [nil]
|
	to: aString is: aRoom
		"a way out. The way back is made too"
		exits at: aString put: aRoom.
		aRoom exits at: (self back: aString) put: self.
		^aRoom
|
	back: aString	| ways |
		ways <- #('north' 'south' 'east' 'west' 'up' 'down').
		ways doWithIndex: [:w :i | w = aString ifTrue: [^ways at: (i even ifTrue: [i - 1] ifFalse: [i + 1])]].
		^'back'
|
	tell
		name asUppercase show. Transcript newLine.
		text showWords.
		things do: [:t | ('There is ' , t withA , ' here.') showWords].
		exits size = 0 ifFalse: [
			'You can go ' show. exits keys do: [:k | k show] separatedBy: [', ' show]. '.' show. Transcript newLine]
]
Methods Thing
	name: aString text: other
		name <- aString. text <- other. fixed <- false. actions <- Dictionary new
|
	name
		^name
|
	text
		^text
|
	text: aString
		text <- aString
|
	withA
		"a fish, or what called: says"
		^long isNil ifTrue: [(name first isVowel ifTrue: ['an '] ifFalse: ['a ']) , name] ifFalse: [long]
|
	called: aString
		long <- aString
|
	fixed
		^fixed
|
	fix
		"nobody can take it"
		fixed <- true
|
	on: aString do: aBlock
		"what happens if somebody says this word to it. The block gets the game"
		actions at: aString put: aBlock
|
	does: aString for: aGame	| b |
		"false: it knows no such word"
		b <- actions at: aString ifAbsent: [^false].
		b value: aGame.
		^true
]
Methods Adventure
	new	| rocks kitchen |
		bag <- List new. over <- false. light <- false.
		room <- self beach.
		rocks <- room to: 'east' is: (Room new name: 'the rocks' text: 'The tide has left a pool here.').
		rocks add: (Thing new name: 'fish' text: 'A small herring. It looks at you, and you look away.').
		kitchen <- room to: 'north' is: self kitchen.
		kitchen to: 'down' is: self cellar
|
	beach
		^Room new name: 'the beach' text: 'Grey sand, and a wind that takes your hat. Clouds are coming up, and it is getting dark. The old lighthouse stands to the north, and it is not lit.'
|
	kitchen	| k |
		k <- Room new name: 'the kitchen' text: 'Nobody has cooked here for years. Iron stairs go up along the wall.'.
		k add: self cat.
		k add: self candle.
		k add: (Thing new name: 'matches' text: 'Three are left.'; called: 'a box of matches').
		^k
|
	cat	| cat |
		cat <- Thing new name: 'cat' text: 'It is very large. It lies on the stairs, and likes it there.'.
		cat fix.
		cat on: 'push' do: [:g | g say: 'You think again when you see its claws.'].
		cat on: 'stroke' do: [:g | g say: 'It purrs, and stays. It looks hungry.'].
		^cat
|
	candle	| c |
		c <- Thing new name: 'candle' text: 'A stump, but it would do for a while.'.
		c on: 'light' do: [:g | (g needs: 'matches') ifTrue: [g light. g say: 'It burns with a small yellow flame.']].
		^c
|
	cellar	| c |
		c <- Room new name: 'the cellar' text: 'Barrels, ropes, and a smell of tar.'.
		c dark: true.
		c add: (Thing new name: 'oil' text: 'A heavy can. FOR THE LAMP, somebody has painted on it.'; called: 'a can of oil').
		^c
|
	lampRoom	| r |
		"what the cat is in the way of"
		r <- Room new name: 'the lamp room' text: 'Glass all round, and the sea below. Far out you see a ship, and she is coming straight for the rocks.'.
		r add: self lamp.
		^r
|
	lamp	| lamp |
		lamp <- Thing new name: 'lamp' text: 'It is as tall as you are, and dry.'.
		lamp fix.
		lamp on: 'fill' do: [:g | (g needs: 'oil') ifTrue: [lamp text: 'It is full of oil.'. g say: 'The oil runs in.']].
		lamp on: 'light' do: [:g | (g needs: 'matches') ifTrue: [
			lamp text = 'It is full of oil.' ifTrue: [g lit] ifFalse: [g say: 'The wick is dry. It glows, and goes out.']]].
		^lamp
|
	lit
		self say: 'The great lamp catches, and turns, and its beam goes out over the water. The ship slowly comes about. Three long blasts of her horn: that was for you. YOU HAVE DONE IT.'.
		self say: 'Stay if you like. There is no attic yet.'
|
	here
		^room
|
	say: aString
		aString showWords
|
	light
		light <- true
|
	thing: aString
		"what is in your bag, or in the room. nil: nothing of that name"
		^bag detect: [:t | t name = aString] ifNone: [room at: aString]
|
	needs: aString
		(bag detect: [:t | t name = aString] ifNone: [nil]) isNil ifTrue: [self say: 'You would need the ' , aString , ' for that.'. ^false].
		^true
|
	play
		over <- false. self dolook.
		[over] whileFalse: [self do: (Transcript ask: '? ')]
|
	do: aString	| verb |
		"one line of the player's. In this order: a way out, a word that the thing knows, a word that the game knows"
		line <- aString. words <- aString asLowercase words.
		words isEmpty ifTrue: [^self].
		verb <- self whole: words first.
		verb = 'describe' ifTrue: [^self describe: aString].
		(room exits includesKey: verb) ifTrue: [^self go: verb].
		(words size > 1 and: [self do: verb with: words last]) ifTrue: [^self].
		(self respondsTo: 'do' , verb) ifTrue: [^self perform: 'do' , verb].
		self say: ((self ways includes: verb) ifTrue: ['There is no way.'] ifFalse: ['You cannot do that here.'])
|
	do: verb with: noun	| t |
		"false: neither the thing nor the game knows that word"
		t <- self thing: noun.
		(t notNil and: [t does: verb for: self]) ifTrue: [^true].
		(self respondsTo: 'do' , verb , ':') ifFalse: [^false].
		self perform: 'do' , verb , ':' with: noun.
		^true
|
	ways
		^#('north' 'south' 'east' 'west' 'up' 'down')
|
	whole: aString
		"n is north"
		aString size = 1 ifFalse: [^aString].
		^self ways detect: [:w | w first = aString first] ifNone: [aString]
|
	go: aString
		room <- room exits at: aString. self dolook
|
	dolook
		(room dark and: [light not]) ifTrue: [^self say: 'It is so dark that you see nothing at all. Up is the way back.'].
		room tell
|
	dolook: aString	| t |
		t <- self thing: aString.
		self say: (t isNil ifTrue: ['You see no such thing.'] ifFalse: [t text])
|
	dotake: aString	| t |
		(room dark and: [light not]) ifTrue: [^self say: 'You feel about in the dark, and find nothing.'].
		t <- room at: aString.
		t isNil ifTrue: [^self say: 'There is none here.'].
		t fixed ifTrue: [^self say: 'That stays where it is.'].
		room remove: t. bag add: t. self say: 'You have it.'
|
	dodrop: aString
		(self needs: aString) ifFalse: [^self].
		room add: (bag remove: (self thing: aString)). self say: 'Done.'
|
	dogive: aString	| cat |
		"the one who wants something is the cat"
		(self needs: aString) ifFalse: [^self].
		cat <- room at: 'cat'.
		cat isNil ifTrue: [^self say: 'There is nobody who wants it.'].
		aString = 'fish' ifFalse: [^self say: 'The cat sniffs at it, and shuts its eyes again.'].
		bag remove: (self thing: 'fish'). room remove: cat. room to: 'up' is: self lampRoom.
		self say: 'The cat takes it, with great dignity, and carries it out of the door. The stairs are free.'
|
	dowhat
		bag isEmpty ifTrue: [^self say: 'Your hands are empty.'].
		'You have ' show. bag do: [:t | t withA show] separatedBy: [', ' show]. '.' show. Transcript newLine
|
	doquit
		over <- true
|
	dohelp
		self say: 'Say where to go, or what to do with what: north, look, take fish, give fish, what, quit. And: dig up the attic, describe, make kite.'
|
	rest: n
		"the words of the line from the one with this number on, with their capitals"
		^(line words copyFrom: n to: words size) inject: '' into: [:s :w | s isEmpty ifTrue: [w] ifFalse: [s , ' ' , w]]
|
	dodig: aString	| way |
		way <- words at: 2.
		words size < 3 ifTrue: [^self say: 'Dig where, and what is it to be? As in: dig up the attic'].
		(room exits includesKey: way) ifTrue: [^self say: 'There is a way already.'].
		room to: way is: (Room new name: (self rest: 3) text: 'It is new, and smells of paint.').
		self say: 'You dig, and saw, and hammer. Now you can go ' , way , '.'
|
	describe: aString
		"with its capitals. The word itself is the first 9 characters"
		aString size < 11 ifTrue: [^self say: 'As in: describe It is full of kites.'].
		room text: (aString copyFrom: 10 to: aString size). self dolook
|
	domake: aString
		room add: (Thing new name: (words at: 2) text: (words size > 2 ifTrue: [self rest: 3] ifFalse: ['It is quite new.'])).
		self say: 'There it is.'
]
