* The dining philosophers. By Tim Budd, out of his Little Smalltalk, version 1 (tests/phil.st). These are his words for it:
*
*     The source code for the Little Smalltalk System may be freely copied provided that the source of all files is acknowledged
*     and that this condition is copied with each file.
*     The Little Smalltalk System is distributed without responsibility for the performance of the program and without any guarantee of maintenance.
*
* Changed for VMH11 in 2026: the form of the file, and each philosopher eats so many times and then says that he is done.
*
*     [DiningPhilosophers new diners: 5 dine: 4] fork: 'philosophers'
*
* They sit round a table, and between two of them lies one fork. To eat one needs both. If all took the left one first, all would wait
* for ever. So those with an even number begin with the left one, and the others with the right one.
Class DiningPhilosophers Object diners forks done
Class Philosopher Object leftFork rightFork myName
Methods DiningPhilosophers
	diners: aNumber dine: time
		diners <- aNumber. done <- Semaphore new.
		forks <- (1 to: diners) collect: [:p | Semaphore new count: 1].
		1 to: diners do: [:p | self seat: p for: time].
		diners timesRepeat: [done wait].
		'All have eaten.' show. Object newLine
|
	seat: p for: time	| who |
		who <- Philosopher new name: p leftFork: (forks at: p) rightFork: (forks at: p \\ diners + 1).
		[time timesRepeat: [who philosophize]. who sleep. done signal] fork
]
Methods Philosopher
	name: aNumber leftFork: lfork rightFork: rfork
		myName <- aNumber. leftFork <- lfork. rightFork <- rfork
|
	philosophize
		self think. self getForks. self eat. self releaseForks
|
	getForks
		myName \\ 2 = 0
			ifTrue: [leftFork wait. rightFork wait]
			ifFalse: [rightFork wait. leftFork wait]
|
	releaseForks
		leftFork signal. rightFork signal
|
	think
		self say: ' is thinking.'.
		10 timesRepeat: [Processor yield]
|
	eat
		self say: ' is eating.'.
		10 timesRepeat: [Processor yield]
|
	sleep
		self say: ' is sleeping.'
|
	say: aString
		('Philosopher ' , myName printString , aString) show. Object newLine
]
