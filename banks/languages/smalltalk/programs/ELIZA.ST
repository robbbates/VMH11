* ELIZA, who listens. Joseph Weizenbaum wrote the first one in 1966. This one is by brackendev (github.com/brackendev/ELIZA-Smalltalk).
* Changed for VMH11 in 2026: it looks for its phrases without regular expressions, and they are at the end of this file.
*
*     eliza := Eliza new
*     eliza talk                 quit ends it
*
* She understands nothing. She looks for the first of her phrases that is in what you say, takes what comes behind it, makes your I and my out of it, and
* puts it into one of her answers in place of the *. The phrases are at the end: a line with : is a phrase, with - an answer. A * in front of a phrase
* means that it may stand anywhere, and else what you say has to begin with it. A line with = is a word of yours, and what she says for it. Write more.
*
* MIT License. Copyright (c) 2018-2020 brackendev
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
Class ElizaRule Object keys answers last
Class Eliza Object rules random turned
Methods ElizaRule
	new
		keys <- List new. answers <- List new. last <- 0
|
	key: aString
		keys add: aString
|
	answer: aString
		answers add: aString
|
	isFull
		^answers isEmpty not
|
	match: aString
		"what comes behind the phrase. nil: it is not there"
		keys do: [:k | | i |
			k first = $*
				ifTrue: [i <- self find: k in: aString. i isNil ifFalse: [^aString]]
				ifFalse: [(self is: k from: 1 at: 1 in: aString) ifTrue: [^aString copyFrom: k size + 1 to: aString size]]].
		^nil
|
	find: key in: aString
		"the * itself is not looked for"
		1 to: aString size - key size + 2 do: [:i | (self is: key from: 2 at: i in: aString) ifTrue: [^i]].
		^nil
|
	is: key from: a at: i in: aString
		i + key size - a > aString size ifTrue: [^false].
		a to: key size do: [:k | (key at: k) == (aString at: i + k - a) ifFalse: [^false]].
		^true
|
	next: aRandom	| n |
		"one of the answers by chance, but not the same twice"
		n <- aRandom next: answers size.
		n = last ifTrue: [n <- n \\ answers size + 1].
		last <- n.
		^answers at: n
]
Methods Eliza
	new
		random <- Random new. turned <- Dictionary new.
		self readRules: (Smalltalk open: 'ELIZA.ST')
|
	readRules: aFile	| l |
		"from the end of this program's own file"
		rules <- List new. rules add: ElizaRule new.
		[(l <- aFile line) isNil] whileFalse: [
			(l size > 4 and: [l first = $*]) ifTrue: [self rule: (l at: 3) is: (l copyFrom: 5 to: l size)]]
|
	rule: aChar is: aString	| w |
		aChar = $= ifTrue: [w <- aString words. turned at: w first put: (aString copyFrom: w first size + 2 to: aString size)].
		aChar = $: ifTrue: [rules last isFull ifTrue: [rules add: ElizaRule new]. rules last key: aString].
		aChar = $- ifTrue: [rules last answer: aString]
|
	talk	| said |
		self say: 'Please tell me what has been bothering you.'.
		[said <- self clean: (Transcript ask: '> ').
		 said isEmpty ifFalse: [self say: (self answer: said)].
		 said = 'quit'] whileFalse: []
|
	say: aString
		aString showWords
|
	clean: aString	| s |
		"small letters, and no . or ! at the end"
		s <- aString asLowercase.
		[s isEmpty not and: ['.! ' includes: s last]] whileTrue: [s <- s copyFrom: 1 to: s size - 1].
		^s
|
	answer: aString	| rest |
		rules do: [:r |
			rest <- r match: aString.
			rest isNil ifFalse: [^self put: (self turn: rest) into: (r next: random)]].
		^'I see.'
|
	turn: aString	| w |
		"I becomes you, and my becomes your"
		w <- (aString last: $?) words.
		^w inject: '' into: [:s :x | (s isEmpty ifTrue: [''] ifFalse: [s , ' ']) , (turned at: x ifAbsent: [x])]
|
	put: rest into: answer	| i |
		i <- answer indexOf: $*.
		i = 0 ifTrue: [^answer].
		^(answer copyFrom: 1 to: i - 1) , rest , (answer copyFrom: i + 1 to: answer size)
]
Methods String
	last: aChar
		"without this character at the end"
		^(self isEmpty not and: [self last = aChar]) ifTrue: [self copyFrom: 1 to: self size - 1] ifFalse: [self]
]
* = am are
* = was were
* = i you
* = i'd you would
* = i've you have
* = i'll you will
* = i'm you are
* = my your
* = are am
* = you've I have
* = you'll I will
* = your my
* = yours mine
* = you me
* = me you
* : i need
* - Why do you need *?
* - Would it really help you to get *?
* - Are you sure you need *?
* : why don't you
* : why dont you
* - Do you really think I don't *?
* - Perhaps eventually I will *.
* - Do you really want me to *?
* : why can't i
* : why cant i
* - Do you think you should be able to *?
* - If you could *, what would you do?
* - I don't know -- why can't you *?
* - Have you really tried?
* : i can't
* : i cant
* - How do you know you can't *?
* - Perhaps you could * if you tried.
* - What would it take for you to *?
* : i am
* - Did you come to me because you are *?
* - How long have you been *?
* - How do you feel about being *?
* : i'm
* - How does being * make you feel?
* - Do you enjoy being *?
* - Why do you tell me you're *?
* - Why do you think you're *?
* : are you
* - Why does it matter whether I am *?
* - Would you prefer it if I were not *?
* - Perhaps you believe I am *.
* - I may be * -- what do you think?
* : what
* - Why do you ask?
* - How would an answer to that help you?
* - What do you think?
* : how
* - How do you suppose?
* - Perhaps you can answer your own question.
* - What is it you're really asking?
* : because
* - Is that the real reason?
* - What other reasons come to mind?
* - Does that reason apply to anything else?
* - If *, what else must be true?
* : *sorry
* - There are many times when no apology is needed.
* - What feelings do you have when you apologize?
* : hello
* - Hello... I'm glad you could drop by today.
* - Hi there... how are you today?
* - Hello, how are you feeling today?
* : i think
* - Do you doubt *?
* - Do you really think so?
* - But you're not sure *?
* : *friend
* - Tell me more about your friends.
* - When you think of a friend, what comes to mind?
* - Why don't you tell me about a childhood friend?
* : yes
* - You seem quite sure.
* - OK, but can you elaborate a bit?
* : *computer
* - Are you really talking about me?
* - Does it seem strange to talk to a computer?
* - How do computers make you feel?
* - Do you feel threatened by computers?
* : is it
* - Do you think it is *?
* - Perhaps it's * -- what do you think?
* - If it were *, what would you do?
* - It could well be that *.
* : it is
* - You seem very certain.
* - If I told you that it probably isn't *, what would you feel?
* : can you
* - What makes you think I can't *?
* - If I could *, then what?
* - Why do you ask if I can *?
* : can i
* - Perhaps you don't want to *.
* - Do you want to be able to *?
* - If you could *, would you?
* : you are
* - Why do you think I am *?
* - Does it please you to think that I'm *?
* - Perhaps you would like me to be *.
* - Perhaps you're really talking about yourself?
* : you're
* - Why do you say I am *?
* - Why do you think I am *?
* - Are we talking about you, or me?
* : i don't
* - Don't you really *?
* - Why don't you *?
* - Do you want to *?
* : i feel
* - Good, tell me more about these feelings.
* - Do you often feel *?
* - When do you usually feel *?
* - When you feel *, what do you do?
* : i have
* - Why do you tell me that you've *?
* - Have you really *?
* - Now that you have *, what will you do next?
* : i would
* - Could you explain why you would *?
* - Why would you *?
* - Who else knows that you would *?
* : is there
* - Do you think there is *?
* - It's likely that there is *.
* - Would you like there to be *?
* : my
* - I see, your *.
* - Why do you say that your *?
* - When your *, how do you feel?
* : you
* - We should be discussing you, not me.
* - Why do you say that about me?
* - Why do you care whether I *?
* : why
* - Why don't you tell me the reason why *?
* - Why do you think *?
* : i want
* - What would it mean to you if you got *?
* - Why do you want *?
* - What would you do if you got *?
* - If you got *, then what would you do?
* : *mother
* - Tell me more about your mother.
* - What was your relationship with your mother like?
* - How do you feel about your mother?
* - How does this relate to your feelings today?
* - Good family relations are important.
* : *father
* - Tell me more about your father.
* - How did your father make you feel?
* - How do you feel about your father?
* - Does your relationship with your father relate to your feelings today?
* - Do you have trouble showing affection with your family?
* : *child
* - Did you have close friends as a child?
* - What is your favorite childhood memory?
* - Do you remember any dreams or nightmares from childhood?
* - Did the other children sometimes tease you?
* - How do you think your childhood experiences relate to your feelings today?
* : *?
* - Why do you ask that?
* - Please consider whether you can answer your own question.
* - Perhaps the answer lies within yourself?
* - Why don't you tell me?
* : quit
* - Thank you for talking with me.
* - Good-bye.
* - Thank you, that will be $150. Have a good day!
* : *
* - Please tell me more.
* - Let's change focus a bit... Tell me about your family.
* - Can you elaborate on that?
* - Why do you say that *?
* - I see.
* - Very interesting.
* - *.
* - I see. And what does that tell you?
* - How does that make you feel?
* - How do you feel when you say that?
