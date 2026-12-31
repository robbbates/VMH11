* Animals: you think of one, and the machine finds it out by asking. If it does not, it learns yours. Written for VMH11, 2026.
* The game is older than most: it was in David Ahl's 101 BASIC Computer Games of 1973, by Arthur Luehrmann, Nathan Teichholtz and Steve North.
*
*     zoo := Animals new
*     zoo play
*     zoo tree                          all that it knows
*     Smalltalk save: 'ZOO'             and it still knows it after the power was off
*
* In BASIC this takes a list of texts with numbers of lines in them. Here a Question is an object that knows two others: where to go on for yes, and
* where for no. Each of those is a Question again, or an Animal. All of them understand the message play. An Animal that was wrong answers with a
* new Question that has it on one side and yours on the other, and whoever sent play puts that in its place. That is all of the learning.
Class Animals Object top
Class Animal Object name
Class Question Object text yes no
Methods Animals
	new
		top <- Question new text: 'Does it live in the water' yes: (Animal new name: 'fish') no:
			(Question new text: 'Can it fly' yes: (Animal new name: 'bird') no: (Animal new name: 'dog'))
|
	play
		[
			'Think of an animal.' show. Transcript newLine.
			top <- top play.
			self yes: 'Again?'] whileTrue: [].
		'I know ' show. top count printString show. ' animals now.' show. Transcript newLine
|
	tree
		top tree: 0
]
Methods Object
	yes: aString	| a |
		"a question. true if the answer begins with a y, and false if it begins with an n"
		[true] whileTrue: [
			a <- (Transcript ask: aString , ' ') asLowercase , ' '.
			(a at: 1) = $y ifTrue: [^true].
			(a at: 1) = $n ifTrue: [^false].
			'Say yes or no.' show. Transcript newLine]
]
Methods Animal
	name: aString	| w |
		"dog, a dog and an owl are all right"
		w <- aString asLowercase words.
		(w size > 1 and: [#('a' 'an' 'the') includes: (w at: 1)]) ifTrue: [w <- w copyFrom: 2 to: w size].
		name <- w inject: '' into: [:s :x | s isEmpty ifTrue: [x] ifFalse: [s , ' ' , x]]
|
	name
		^name
|
	withA
		^(name isEmpty not and: [(name at: 1) isVowel]) ifTrue: ['an ' , name] ifFalse: ['a ' , name]
|
	play
		(self yes: 'Is it ' , self withA , '?') ifFalse: [^self learn].
		'I thought so!' show. Transcript newLine
|
	learn	| other text yes |
		other <- Animal new name: (Transcript ask: 'I give up. What is it? ').
		other name isEmpty ifTrue: [^self].
		text <- Transcript ask: 'What could I ask, to tell ' , other withA , ' from ' , self withA , '? '.
		text isEmpty ifTrue: [^self].
		text last = $? ifTrue: [text <- text copyFrom: 1 to: text size - 1].
		yes <- self yes: 'And for ' , other withA , ', is that a yes?'.
		^Question new text: text yes: (yes ifTrue: [other] ifFalse: [self]) no: (yes ifTrue: [self] ifFalse: [other])
|
	count
		^1
|
	tree: n
		n timesRepeat: ['    ' show]. self withA show. Transcript newLine
]
Methods Question
	text: aString yes: a no: b
		text <- aString. yes <- a. no <- b
|
	play
		(self yes: text , '?') ifTrue: [yes <- yes play] ifFalse: [no <- no play]
|
	count
		^yes count + no count
|
	tree: n
		n timesRepeat: ['    ' show]. text show. '?' show. Transcript newLine.
		yes tree: n + 1. no tree: n + 1
]
