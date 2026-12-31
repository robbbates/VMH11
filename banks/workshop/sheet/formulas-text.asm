; ============================================================
;  And these are formulas, as those in FUNCTION.TXT, which are read in behind them. For each one its length, and then its text and a 0. A letter takes one
;  byte of ROM: as a program each of them would be two or three times as long. The names that begin with _ are only for the others
; ============================================================
FUNS    = HERE
        STI #23
        TEXT "ABS(X)=IF(X<0,-X,X+0)\0"
        STI #25
        TEXT "NOT(X)=IF(X,FALSE,TRUE)\0"
        STI #14
        TEXT "VALUE(X)=X+0\0"
        STI #14
        TEXT "SQRT(X)=X^.5\0"
        STI #37
        TEXT "DATE(Y,M,D)=_D(Y,M,D,INT((M-1)/12))\0"
; the first of the month, by way of its text. A month 13 is January
        STI #41
        TEXT "_D(Y,M,D,K)=VALUE(M-12*K&"
        STI #34
        TEXT "/1/"
        STI #34
        TEXT "&Y+K)+D-1"
        STI #0
; x^y, if y is not whole
        STI #34
W_LINE = HERE
        TEXT "_W(X,Y)=IF(X,_R(EXP(Y*LN(X))),0)\0"
; to 11 digits: so the root of 9 is 3
        STI #25
        TEXT "_R(X)=ROUND(X,10-_P(X))\0"
; 10^n times e^z, with z from 0 to 2.3
        STI #25
        TEXT "EXP(X)=_E(X,INT(X/2.3))\0"
        STI #41
        TEXT "_E(X,N)=10^N*_S(1,X-N*2.302585092994,0)\0"
; x is 10^n times y, with y from 1 to 10
        STI #28
        TEXT "LN(X)=_L(X/10^_P(X),_P(X))\0"
; 2.30... is ln 10, and 1.09... is ln 3
        STI #71
        TEXT "_L(Y,N)=ROUND(N*2.302585092994+1.098612288668+2*_T((Y-3)/(Y+3),1),13)\0"
        STI #23
        TEXT "_T(Y,A)=_S(Y,A*Y*Y,1)\0"
; less n times pi: then it is -pi/2 to pi/2
        STI #41
        TEXT "SIN(X)=ROUND(_I(X,INT(X/3.1416+.5)),11)\0"
; (for an odd n the sign turns)
        STI #50
        TEXT "_I(X,N)=_J(X-N*3.14159265359)*(1-2*N+4*INT(N/2))\0"
        STI #20
        TEXT "_J(Y)=_S(Y,-Y*Y,3)\0"
        STI #33
        TEXT "ATAN(X)=IF(X<0,-1,1)*_A(ABS(X))\0"
; more than 1: a quarter of a circle less the angle of 1/x
        STI #29
        TEXT "_A(X)=_C(X>1,IF(X>1,1/X,X))\0"
; 0.38... is the angle whose tangent is 0.4: that brings y below 0.43
        STI #93
        TEXT "_C(A,Y)=ROUND(IF(A,1.570796326795,0)+IF(A,-1,1)*(.3805063771124+_T((Y-.4)/(1+.4*Y),-1)),13)\0"
        STI #0
FUSER   = HERE-1                ; here those of FUNCTION.TXT begin
