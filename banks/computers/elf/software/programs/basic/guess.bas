10 rem guess the number. Any number to start from: another one, another game
20 input "a number to start from";s
30 for i=1 to s
40 n=rnd(100)
50 next i
60 n=n+1
70 t=0
80 print "i think of a number from 1 to 100."
90 input "your guess";g
100 t=t+1
110 if g<n then print "higher"
120 if g>n then print "lower"
130 if g<>n then goto 90
140 print "yes! you needed ";t;" guesses."
150 end
