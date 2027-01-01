10 rem the primes up to 100, with a sieve
20 dim p(100)
30 for i=2 to 100
40 p(i)=1
50 next i
60 for i=2 to 100
70 if p(i)=0 then goto 120
80 print i;" ";
85 if i>10 then goto 120
90 for j=i*i to 100 step i
100 p(j)=0
110 next j
120 next i
130 print
140 end
