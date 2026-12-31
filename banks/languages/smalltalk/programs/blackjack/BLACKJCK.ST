* Blackjack. By Greg Donald (github.com/gdonald/blackjack-st), in GNU Smalltalk, 2024.
* Changed for VMH11 on 31 December 2026: chips and no cents, cards as letters (TH is the ten of hearts), no colors, no file; one loop plays the hands where
* each step called the next one; the dealer looks for a blackjack at once; and insurance is a bet of its own, half of yours, that he has one. It pays double.
*
*     Blackjack new play
*     Blackjack new decks: 6; play
*
* Come nearer to 21 than the dealer, but not over it. An ace is 1 or 11, and J, Q and K are 10. The dealer takes cards up to 17, and one more if an ace is
* an 11 in it. Two cards that make 21 are a blackjack, and it pays three for two.
*
* This program is free software; you can redistribute it and/or modify it under the terms of the GNU General Public License, version 2, as published by the
* Free Software Foundation. It comes without any warranty. The whole licence is in LICENSE.txt, beside this file in VMH11's repository.
Class Card Object value suit
Class Shoe Object cards dealt decks random
Class Hand Object cards
Class DealerHand Hand hidden
Class PlayerHand Hand bet status stood
Class Blackjack Object shoe dealer hands money bet insurance current over
Methods Card
	value: v suit: s
		value <- v. suit <- s
|
	value
		^value
|
	points
		^value min: 10
|
	show
		('A23456789TJQK' at: value) show. ('SHCD' at: suit) show. ' ' show
]
Methods Shoe
	decks: n	| i |
		decks <- n. random <- Random new. i <- 0.
		cards <- Array new: n * 52.
		n timesRepeat: [1 to: 4 do: [:s | 1 to: 13 do: [:v | cards at: (i <- i + 1) put: (Card new value: v suit: s)]]].
		self shuffle
|
	shuffle	| k c |
		"each place from the last one down gets one of those that are left"
		cards size to: 2 by: -1 do: [:i | k <- random next: i. c <- cards at: i. cards at: i put: (cards at: k). cards at: k put: c].
		dealt <- 0
|
	next
		dealt <- dealt + 1. ^cards at: dealt
|
	needToShuffle
		"the more decks there are, the longer it can wait"
		^dealt > (cards size // 13 * (#(80 81 82 84 86 89 92 95) at: decks) // 100 * 13)
]
Methods Hand
	new
		cards <- List new
|
	add: aCard
		cards add: aCard
|
	size
		^cards size
|
	points: some	| n ace |
		"one ace is an 11 where that is not too much"
		n <- 0. ace <- false.
		some do: [:c | n <- n + c points. c value = 1 ifTrue: [ace <- true]].
		^(ace and: [n < 12]) ifTrue: [n + 10] ifFalse: [n]
|
	points
		^self points: cards
|
	isBusted
		^self points > 21
|
	isBlackjack
		^cards size = 2 and: [self points = 21]
]
Methods DealerHand
	hidden: aBoolean
		hidden <- aBoolean
|
	upcardIsAce
		^cards first value = 1
|
	mustDraw	| hard |
		"up to 16, and at 17 too if it has an ace as 11"
		hard <- cards inject: 0 into: [:n :c | n + c points].
		^hard < 17 and: [self points < 18]
|
	show
		'Dealer: ' show.
		hidden
			ifTrue: [cards first show. '??  ' show. (self points: (List new add: cards first; yourself)) printString show]
			ifFalse: [cards do: [:c | c show]. ' ' show. self points printString show].
		Transcript newLine
]
Methods PlayerHand
	bet: n
		bet <- n. status <- ''. stood <- false
|
	bet
		^bet
|
	stand
		stood <- true
|
	double
		bet <- bet * 2. stood <- true
|
	isDone
		^stood or: [self points > 20]
|
	isPair
		^cards size = 2 and: [cards first value = cards last value]
|
	split
		^PlayerHand new bet: bet; add: cards removeFirst; yourself
|
	against: aDealer	| d |
		"what I have won, with a minus if I have lost it"
		self isBusted ifTrue: [status <- 'Busted!'. ^0 - bet].
		d <- aDealer points.
		(aDealer isBusted or: [self points > d]) ifTrue: [
			self isBlackjack ifTrue: [status <- 'Blackjack!'. ^bet * 3 // 2].
			status <- 'You win!'. ^bet].
		self points = d ifTrue: [status <- 'Nobody wins.'. ^0].
		status <- 'You lose.'. ^0 - bet
|
	show
		cards do: [:c | c show]. ' ' show. self points printString show.
		'  bet ' show. bet printString show. '  ' show. status show
]
Methods Blackjack
	new
		money <- 200. bet <- 10. self decks: 1
|
	decks: n
		shoe <- Shoe new decks: ((n max: 1) min: 8)
|
	play
		over <- false.
		[over] whileFalse: [self playHand. self options]
|
	deal
		shoe needToShuffle ifTrue: ['The cards are shuffled.' show. Transcript newLine. shoe shuffle].
		insurance <- 0. current <- 0.
		dealer <- DealerHand new hidden: true.
		hands <- List new. hands add: (PlayerHand new bet: bet).
		2 timesRepeat: [hands first add: shoe next. dealer add: shoe next]
|
	playHand
		self deal.
		dealer upcardIsAce ifTrue: [self askInsurance].
		dealer isBlackjack ifFalse: [self playHands].
		dealer hidden: false.
		(hands detect: [:h | (h isBusted or: [h isBlackjack]) not] ifNone: [nil]) isNil
			ifFalse: [[dealer mustDraw] whileTrue: [dealer add: shoe next]].
		self pay. current <- 0. self show.
		money < 10 ifTrue: ['You are broke. Somebody lends you 200.' show. Transcript newLine. money <- money + 200].
		bet <- ((bet min: money) max: 10) // 2 * 2
|
	canPay: n
		"for all bets on the table, and this one too"
		^(hands inject: n into: [:s :h | s + h bet]) <= money
|
	askInsurance
		self show.
		(self canPay: bet // 2) ifFalse: [^self].
		(self ask: 'Insurance? (Y) yes (N) no' for: 'yn') = $y ifTrue: [insurance <- bet // 2]
|
	playHands	| h |
		"a hand that is split puts another one at the end"
		current <- 1.
		[current <= hands size] whileTrue: [
			h <- hands at: current.
			h size = 1 ifTrue: [h add: shoe next].
			[h isDone] whileFalse: [self show. self turn: h].
			current <- current + 1]
|
	turn: h	| text keys c |
		text <- '(H) hit (S) stand'. keys <- 'hs'.
		(h size = 2 and: [self canPay: h bet]) ifTrue: [
			text <- text , ' (D) double'. keys <- keys , 'd'.
			(h isPair and: [hands size < 7]) ifTrue: [text <- text , ' (P) split'. keys <- keys , 'p']].
		c <- self ask: text for: keys.
		c = $h ifTrue: [h add: shoe next].
		c = $s ifTrue: [h stand].
		c = $d ifTrue: [h double. h add: shoe next].
		c = $p ifTrue: [hands add: h split. h add: shoe next]
|
	pay
		insurance > 0 ifTrue: [money <- money + (dealer isBlackjack ifTrue: [insurance * 2] ifFalse: [0 - insurance])].
		hands do: [:h | money <- money + (h against: dealer)]
|
	show
		Transcript newLine. dealer show.
		hands doWithIndex: [:h :i |
			(i = current ifTrue: ['You ->  '] ifFalse: ['You:    ']) show. h show. Transcript newLine].
		'You have ' show. money printString show. ' chips.' show. Transcript newLine
|
	ask: aString for: keys	| c |
		"one of these keys, and no ENTER"
		aString show. ' ' show.
		[c <- Transcript key asChar asLowercase. keys includes: c] whileFalse: [].
		c show. Transcript newLine.
		^c
|
	options	| c |
		c <- self ask: '(D) deal (B) another bet (Q) quit' for: 'dbq'.
		c = $q ifTrue: [over <- true].
		c = $b ifTrue: [
			c <- self ask: '(1) 10 (2) 20 (3) 50 (4) 100 (5) all' for: '12345'.
			bet <- (c = $5 ifTrue: [money] ifFalse: [(#(10 20 50 100) at: c digitValue) min: money]) // 2 * 2]
]
