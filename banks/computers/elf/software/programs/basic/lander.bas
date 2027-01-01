10 rem land on the moon. each second you say how much fuel to burn, 0 to 9
20 rem 2 a second pulls you down, and each unit of fuel takes 1 off that
30 h=120: v=0: f=60
40 print "height ";h;"  speed ";v;"  fuel ";f
50 input "burn";b
60 if b<0 then b=0
70 if b>9 then b=9
80 if b>f then b=f
90 f=f-b
100 v=v+2-b
110 h=h-v
120 if h>0 then goto 40
130 if v<4 then print "the eagle has landed."
140 if v>=4 then print "you made a new crater, at speed ";v
150 end
