#!/usr/bin/env python3
"""Compare the BASIC in ROM bank 2, fbasic.bin, with its reference, tools/ref_fbasic.py.

    python3 tools/test_fbasic.py              every test: bank 1's, this BASIC's own, random ones
    python3 tools/test_fbasic.py --only dec_  only the tests whose names start so
    python3 tools/test_fbasic.py --ref        the reference alone (no ROM needed)
    python3 tools/test_fbasic.py --part 1/4   every fourth test: run 1/4 to 4/4 side by side to be done sooner

It runs every test of tools/test_basic.py (bank 1's BASIC), with this BASIC's reference in
place of bank 1's, and then its own: the decimal numbers (names dec_...), and random programs
that are run twice, once as they are and once with every whole number in them written as a
decimal one, (n+.5-.5). The two runs must print the same: a program can never tell a whole
number from a decimal one of the same value.

The options are tools/test_basic.py's. --programs runs bank 1's programs in banks/languages/basic/programs, and
then this BASIC's own in banks/languages/float-basic/programs, which need decimal numbers.
"""
import os
import random
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import places                                             # noqa: E402
import ref_fbasic                                                                 # noqa: E402

sys.modules['ref_basic'] = ref_fbasic           # bank 1's tests, held to this reference
import harness_basic                                                              # noqa: E402

_run = harness_basic.run


def run_fbasic(keys, timed=(), **more):
    more.setdefault('rom', 'fbasic')
    return _run(keys, timed, **more)


harness_basic.run = run_fbasic
import test_basic                                                                 # noqa: E402
from test_basic import T, P                                                       # noqa: E402,F401

# ---- the programs in banks/languages/float-basic/programs, run with --programs after bank 1's: each with the keys typed
#      after RUN
OWN_PROGRAMS = [('TEMPS', []), ('PI', []), ('STATS', []), ('LOAN', ['10000', '6', '5']), ('LOAN', ['5000', '0', '1'])]
test_basic.PROGRAMS = test_basic.PROGRAMS + OWN_PROGRAMS
_program_keys = test_basic.program_keys


def program_keys(name, answers):
    if (name, answers) not in OWN_PROGRAMS:
        return _program_keys(name, answers)
    with open(os.path.join(places.programs('fbasic'), name + '.BAS'), 'rb') as f:
        return f.read() + test_basic.keys_of(['RUN'] + list(answers))


test_basic.program_keys = program_keys

# ---- what this ROM has and ROM bank 1's has not. (tools/basic_have.txt is ROM bank 1's list)
_read_have = test_basic.read_have
test_basic.read_have = lambda: _read_have() | set(ref_fbasic.MATH) | set(ref_fbasic.OWN_WORDS)

# =========================================================================== decimal numbers
T('dec_divide', 'PRINT 10/4;1/3;2/3;-7/2;100/7/2', 'PRINT 6/3;-32768/-1;7/7;0/5')
T('dec_print', 'PRINT .1+.2;1E6;999999;1E-3;.0001;1.5E-10;123456789;-0.5;3.0',
  'PRINT 1E38*1.5;1.70141E38', 'PRINT 1/0')
T('dec_literals', '10 A=1.5:B=.25:C=2.5E3:D=1E-2', '20 PRINT A;B;C;D;A*B;C+D', 'LIST', 'RUN')
T('dec_too_big', '10 PRINT 1E39', 'LIST', 'PRINT 1E38*10', 'PRINT 1.7E38+1E38')
T('dec_whole_over', 'PRINT 32767+1;200*200;-32768-1;-(-32768);ABS(-32768)', 'A=32767:A=A+1:PRINT A;A-1')
T('dec_compare', 'PRINT .1+.2=.3;1/3*3=1;2.5>2;-.5<0;1E10>32767;1.5<>1.5')
T('dec_int_ops', 'PRINT 7.9 MOD 3;-7.9 MOD 3;5.5 AND 3;NOT 1.5;2.7 OR 4', 'PRINT 40000 MOD 7',
  'PRINT -32768.5 AND 1', 'PRINT 32767.9 AND 1')
T('dec_strings', 'PRINT STR$(2.5);STR$(-1E10);VAL("1.5E3");VAL(" -.25");VAL("+7");VAL("x")',
  'PRINT LEFT$("hello",2.9);MID$("hello",2.5,2.5);CHR$(65.7);STRING$(2.9,66)')
T('dec_input', '10 INPUT A,B', '20 PRINT A;B;A+B', 'RUN', '1.5,2.25', 'RUN', '-.5E1, +3', 'RUN', 'abc', '1E2,1E-2')
T('dec_read', '10 READ A,B,C:PRINT A;B;C', '20 DATA 1.5, -2E3 ,.125', 'RUN')
T('dec_for', '10 FOR I=0 TO 1 STEP .25:PRINT I;:NEXT', '20 PRINT', '30 FOR J=1.5 TO -1 STEP -1:PRINT J;:NEXT',
  '40 PRINT:FOR K=32765 TO 32769:PRINT K;:NEXT', 'RUN')
T('dec_arrays', '10 DIM A(5)', '20 FOR I=0 TO 5:A(I)=I/2:NEXT', '30 PRINT A(1.9);A(5);A(4.5)', 'RUN',
  'PRINT A(-0.5)', 'PRINT A(6)')
T('dec_lines', '10 PRINT "A":GOTO 30.7', '30 PRINT "C":GOSUB 40000', '40000 PRINT "S":RETURN', 'RUN', 'LIST 40000',
  'GOTO 65536')
T('dec_if', '10 IF .5 THEN PRINT "Y"', '20 IF 0.0 THEN PRINT "N" ELSE PRINT "E"', 'RUN')
T('dec_func', 'PRINT ABS(-2.5);SGN(-.1);SGN(0.0);SQR(17.9)', 'PRINT RND(.5)')
T('dec_names', 'A1=1.5:A=2', 'PRINT A1;A 1;A', 'B$="x":PRINT B$;B')
T('dec_fre', 'PRINT FRE(0)', '10 A=1.5', 'PRINT FRE(0)', 'A$="X":DIM B(9)', 'PRINT FRE(0)', 'RUN', 'PRINT FRE(0)')
T('dec_dim', 'DIM A(32767)', 'DIM B(4000):B(4000)=2.5:PRINT B(4000);B(3999)', 'DIM C(-1)', 'DIM D(2.5):PRINT D(2)')
T('dim_two', 'DIM A(8,8)', 'A(3,4)=5.5:A(4,3)=7:PRINT A(3,4);A(4,3);A(0,0);A(8,8)', 'PRINT A(3)', 'PRINT A(3,4,5)',
  'PRINT A(9,0)', 'PRINT A(0,9)', 'A(-1,0)=1', 'A(0,-1)=1', 'DIM A(3)', 'DIM A(3,3)', 'PRINT A(40000,1)', 'PRINT A(1,40000)')
T('dim_auto', 'B(1,2,3)=9:PRINT B(1,2,3);B(3,2,1);B(10,10,10);FRE(0)', 'PRINT B(1,2,11)', 'PRINT B(1,2)', 'C(1)=1:PRINT C(1,1)',
  'PRINT D(1,1,1,1)', 'PRINT E(11,1);FRE(0)', 'PRINT E(1,1);FRE(0)')
T('dim_errors', 'DIM C(300,300)', 'DIM C(3,-1)', 'DIM C(-1,3)', 'DIM C(40000,-1)', 'DIM C(-1,40000)', 'DIM C(3,"X")', 'DIM C("X",3)',
  'DIM C("X")', 'DIM C(3,3', 'DIM C(3,,3)', 'DIM C()', 'PRINT C(1,"X")', 'PRINT C("X",1)', 'PRINT (1,2)', 'C(1,2=3', 'PRINT FRE(0)',
  'A(5)=1:DIM C(3,4,5),D(2,2):PRINT A(5);C(3,4,5);FRE(0)')
T('dim_whole', 'DIM C%(3,4,5):C%(3,4,5)=-7.9:C%(0,0,0)=98:PRINT C%(3,4,5);C%(0,0,0);C%(3,4,4);FRE(0)', 'PRINT C%(4,0,0)', 'DIM D%(2,2),E%(1,1,2,1):PRINT FRE(0)')
P('dim_fill', ['10 DIM A(4,3),B%(2,3,4),C(1,2,1,2)', '20 FOR I=0 TO 4:FOR J=0 TO 3:A(I,J)=I*10+J+.5:NEXT J,I',
  '30 FOR I=0 TO 2:FOR J=0 TO 3:FOR K=0 TO 4:B%(I,J,K)=I*100+J*10+K:NEXT K,J,I',
  '40 FOR I=0 TO 1:FOR J=0 TO 2:FOR K=0 TO 1:FOR L=0 TO 2:C(I,J,K,L)=I*1000+J*100+K*10+L:NEXT L,K,J,I',
  '50 FOR I=0 TO 4:FOR J=0 TO 3:PRINT A(I,J);:NEXT J,I:PRINT',
  '60 FOR I=0 TO 2:FOR J=0 TO 3:FOR K=0 TO 4:PRINT B%(I,J,K);:NEXT K,J,I:PRINT',
  '70 FOR I=0 TO 1:FOR J=0 TO 2:FOR K=0 TO 1:FOR L=0 TO 2:PRINT C(I,J,K,L);:NEXT L,K,J,I'])
T('dim_nest', 'DIM A(5,5):A(1,2)=3:A(3,1)=4:PRINT A(A(1,2),A(0,0)+1);A(A(A(0,0)+1,2),1)+A(1.9,2.9)', 'A(A(1,2),A(3,1))=8:PRINT A(3,4);-A(3,4)^2')
T('dim_big', 'DIM A(69,69):A(69,69)=1:A(0,69)=2:A(69,0)=3:PRINT A(69,69);A(0,69);A(69,0);A(68,69);FRE(0)', 'DIM B(9,9)', 'DIM B%(5,5)', 'PRINT B(1)',
  'DIM C%(260,1)', 'CLEAR:DIM C%(260,3):FOR I=0 TO 260:C%(I,3)=I:NEXT:PRINT C%(255,3);C%(256,3);C%(260,3);C%(0,3)')
P('dim_input', ['10 DIM A(2,2):READ A(1,1),A(2,2),A(1,2):PRINT A(1,1);A(2,2);A(1,2)', '20 INPUT A(0,1),A(1,0):PRINT A(0,1);A(1,0)', '30 DATA 5,6.5,7'], '3,4')
T('sarr', 'DIM A$(20)', 'A$(3)="hello":A$(20)=A$(3)+"!":PRINT A$(3);A$(20);"[";A$(0);"]";LEN(A$(1))', 'PRINT A$(21)', 'PRINT A$(1,2)', 'DIM A$(2)',
  'A$(1)=1', 'A$(1)=', 'A(1)="x"', 'A$="own":A(2)=7:A%(2)=8:PRINT A$;A(2);A%(2);A$(2);A$(3)', 'PRINT A$(3)=A$;A$(3)<A$(20);A$(3)+1')
T('sarr_two', 'DIM B$(5,3)', 'B$(5,3)="z":B$(0,0)="a":B$(5,0)=B$(0,0)+B$(5,3):PRINT B$(5,0);B$(5,3);B$(0,3);B$(0,0);FRE(0)', 'PRINT B$(6,0)', 'PRINT B$(1)',
  'DIM C$(2,2,2),D(2),E%(3):C$(2,2,2)="q":D(2)=1.5:E%(3)=4:PRINT C$(2,2,2);C$(0,0,0);D(2);E%(3);FRE(0)')
T('sarr_auto', 'Q$(10)="ten":PRINT Q$(10);Q$(9);FRE(0)', 'Q$(11)="x"', 'PRINT R$(3);"!";FRE(0)', 'PRINT LEN(R$(11))', 'AB$(1)="two":PRINT AB$(1);AB$;A1$(0);FRE(0)')
T('sarr_grow', 'FOR I=0 TO 16:A$(1)=A$(1)+"0123456789ABCDEF":A$(2)="x":PRINT LEN(A$(1));FRE(0):NEXT', 'PRINT A$(1)', 'A$(1)="s":PRINT A$(1);FRE(0)',
  'A$(3)=STRING$(15,65):PRINT FRE(0):A$(3)=A$(3)+"B":PRINT A$(3);FRE(0):A$(3)=A$(3):PRINT A$(3);A$(2)', 'A$(4)=A$(1)+A$(3):A$(1)=A$(4):PRINT A$(4);A$(1)',
  'A$(5)=STRING$(255,66):PRINT LEN(A$(5));A$(5)=STRING$(255,66);FRE(0)', 'A$(5)="":PRINT "[";A$(5);"]";LEN(A$(5));FRE(0)')
T('sarr_full', 'DIM A$(200):FOR I=0 TO 200:A$(I)=STRING$(200,65+I MOD 26):NEXT', 'PRINT I;FRE(0);A$(I-1);LEFT$(A$(0),3);A$(I)', 'A$(I)="fits":PRINT A$(I);A$(I-1)',
  'B$="no room":PRINT B$', 'CLEAR:PRINT A$(0);FRE(0)', 'DIM A$(5000)', 'DIM A$(3):PRINT FRE(0)')
P('sarr_sort', ['10 DIM N$(9):FOR I=0 TO 9:READ N$(I):NEXT', '20 F=0:FOR I=0 TO 8:IF N$(I)>N$(I+1) THEN T$=N$(I):N$(I)=N$(I+1):N$(I+1)=T$:F=1', '30 NEXT:IF F THEN 20',
  '40 FOR I=0 TO 9:PRINT N$(I);" ";:NEXT', '50 DATA pear,fig,"apple, red",kiwi,a much longer name than fifteen,plum,date,lime,,banana'])
P('sarr_input', ['10 INPUT "who";N$(1),N$(2):LINE INPUT N$(3):PRINT N$(1);"/";N$(2);"/";N$(3)', '20 INPUT A$(N$(1)="x"),B$'], 'ann, bob', 'a, "line" of it', 'c,d')
P('sarr_names', ['10 A!(3)=4.5:PRINT A(3);A!(3);A!(3)*2:A1!(1)=2:PRINT A1(1)', '20 FOR I=1 TO 3:GOSUB 40:NEXT', '30 PRINT S$(1);S$(2);S$(3):END', '40 FOR J=1 TO I:S$(I)=S$(I)+CHR$(64+J):NEXT:RETURN'])
T('sarr_errors', 'PRINT A$(', 'PRINT A$("x")', 'PRINT A$(-1)', 'FOR A$(1)=1 TO 2', 'NEXT A$(1)', 'DIM A$', 'DIM A', 'DIM A%', 'DIM A$(3)B', 'PRINT "x"(1)', 'PRINT LEFT$(A$(1),1);MID$(A$(1),1)', 'DEF FNA$(X)=1',
  'PRINT -A$(1)', 'PRINT A$$', 'DIM A!(20):A(20)=1:PRINT A(20)', 'A$(1)=STRING$(200,65)+STRING$(56,66)', 'PRINT A$(1);FRE(0)')
T('def_fn', 'DEF FNA(X)=X', '10 DEF FNA(X)=X*X+Y:Y=1:X=9:PRINT FNA(3);X;FNA(X)', '20 DEF FNB(A1)=FNA(A1)+A1:PRINT FNB(2);A1', '30 DEF FNA(X)=INT(X/2):PRINT FNA(5);FNB(5)',
  '40 PRINT FNC(1)', 'RUN', 'PRINT FNA(7)', 'PRINT FNA', 'PRINT FNA("x")', '10 DEF FNA(X)="s"', 'RUN 10', 'PRINT FNA(1)', '10 DEF FNA(X)=1/X', 'RUN 10', 'PRINT FNA(0)')
T('math', 'PRINT INT(2.7);INT(-2.7);INT(-3);INT(1E10)', 'PRINT SIN(1);COS(1);TAN(1);ATN(1);LOG(2);EXP(1)', 'PRINT 2^10;2^-1;2^.5;(-2)^3;-2^2;0^0', 'PRINT (-2)^.5', 'PRINT LOG(0)', 'PRINT INT("x")',
  'FOR I=1 TO 5:PRINT INT(RND(1)*6)+1;:NEXT:PRINT RND(0)=RND(0)')
P('old_go_to', ['10 GO TO 30', '20 PRINT "N"', '30 IF 1 GO TO 50', '40 PRINT "N"', '50 ON 2 GO TO 20,60', '60 ON 1 GO TO 70', '70 IF 0 THEN GO TO 20 ELSE GO TO 80', '80 GO=5:PRINT GO;:FOR I=1 TO GO:NEXT:PRINT I'], 'LIST')
T('old_plus', 'PRINT +5;+-5;-+5;3-+2;+"x";-(+2)^2', 'PRINT +', 'A=+3:PRINT A;+A;2*+A')
P('old_tick', ["10 'a remark: PRINT 1", "20 A=1:PRINT A'and this", "30 IF A THEN PRINT \"it's\" 'yes", "40 DATA it's,2:READ A$,B:PRINT A$;B", "50 REM it's", "60 GOTO 70'on", "70 PRINT 'nothing"], 'LIST', "PRINT 5'x")
P('old_clear', ['10 A=5:CLEAR 1000:PRINT A', '20 CLEAR:CLEAR 50:PRINT "Y"'], 'CLEAR 100', 'CLEAR 100,200')
P('old_names', ['10 DELAY=3:PRINT DELAY;DE;DEW12;DEF1', '20 TIME$="x":TI(3)=4:TIMER%(2)=5.5:TIM%=7:PRINT TIME$;TI$;TIME(3);TIM%(2);TIMES%', '30 FOR DELAY=1 TO 3:NEXT DELAY:PRINT DEL', '40 X12=5:X1=X12+1:PRINT X1;X12;X199',
  '50 DIM NAME$(3):NAME$(1)="n":PRINT NA$(1);NAME!(1)', '60 INPUT LASTNAME$,YEAR:PRINT LA$;YE'], 'ann,78', 'LIST', 'PRINT A 1 2;AB C')
P('old_big', ['10 DIM A(80,80):A(80,80)=1:PRINT A(80,80);FRE(0)', '20 DIM B$(10):FOR I=0 TO 10:B$(I)=STRING$(250,65+I):NEXT:PRINT FRE(0);B$(3)=STRING$(250,68);B$(0)<B$(1)', '30 C$="x":PRINT C$;FRE(0)', '40 DIM D(6000)'], 'LIST 10', 'DIM D(1000)')
P('data_colon', ['10 DATA 1,2,3:PRINT "HERE":DATA 4:DATA:PRINT "TOO"', '20 READ A,B,C,D:PRINT A;B;C;D:READ E$:PRINT "[";E$;"]"', '30 READ E'], 'LIST')
P('data_quotes', ['10 READ A$,B$,C$,D$:PRINT A$;"/";B$;"/";C$;"/";D$', '20 DATA "a:b" , x"c:d , e : DATA "f,:PRINT"', '30 READ A$'], 'LIST 20')
T('data_open_quote', '10 DATA "a:PRINT 1', '20 READ A$:PRINT A$', 'LIST', 'RUN')
T('data_direct', 'DATA 1:PRINT "Y":REM x:PRINT "N"', '10 REM "x:DATA 5', '20 REM:DATA 6', '30 DATA 7:REM:DATA 8', 'READ A:PRINT A:READ A', 'LIST')
P('data_if', ['10 FOR I=0 TO 1:IF I THEN DATA 1,ELSE:PRINT "T" ELSE PRINT "F"', '20 NEXT', '30 IF 0 THEN DATA "x:ELSE"',
  '40 IF 0 THEN DATA 5:PRINT "N":IF 1 THEN DATA 6 ELSE:PRINT "N" ELSE PRINT "N" ELSE PRINT "Y"', '50 READ A,A$,B$,C,D$:PRINT A;A$;B$;C;D$'])
P('data_more_after', ['10 FOR I=1 TO 6:READ A$:PRINT A$;".";:NEXT', '20 PRINT 1.5;"DATA 9":DATA A,B:PRINT 300;:DATA C:X=1.25E3:DATA D,E', '30 DATA F'])
P('data_restore', ['10 READ A,B,C:RESTORE:READ D,E:PRINT A;B;C;D;E', '20 DATA 1:DATA 2:DATA 3'])
P('data_def', ['10 DEF FNA(X)=X*1.5+300+LEN("a:b"):PRINT FNA(2):DEF FNB(X)=X', '20 IF 1 THEN DEF FNC(X)=X+1 ELSE PRINT "N"', '30 PRINT FNB(3);FNC(4)'])
T('dec_poke', 'POKE 30000.5,65.9:PRINT PEEK(30000)', 'POKE -1,1', 'PRINT PEEK(70000)')
T('instr', 'A$="HELLO WORLD":PRINT INSTR(A$,"O");INSTR(6,A$,"O");INSTR(9,A$,"O");INSTR(A$,"WORLD");INSTR(A$,"WORLDS");INSTR(A$,A$);INSTR(A$,"x")',
  'PRINT INSTR(A$,"");INSTR(5,A$,"");INSTR(11,A$,"");INSTR(12,A$,"");INSTR("","");INSTR("","A");INSTR(11,A$,"D");INSTR(12,A$,"D");INSTR(200,A$,"D")',
  'PRINT INSTR("AAAAB","AAB");INSTR("ABABAC","ABAC");1+INSTR(A$+"!","D"+"!")*2;INSTR(2.7,"ABAB","AB");MID$(A$,INSTR(A$," ")+1)',
  'B$=STRING$(255,65):PRINT INSTR(B$,"B");INSTR(255,B$,"A");INSTR(255,B$,"AA");INSTR(B$,B$):MID$="x"')
T('instr_errors', 'PRINT INSTR("A")', 'PRINT INSTR(1)', 'PRINT INSTR("A",1)', 'PRINT INSTR(1,"A")', 'PRINT INSTR(1,2,"A")', 'PRINT INSTR("A","B","A")', 'PRINT INSTR("A",2,"A")', 'PRINT INSTR(0,"A","A")',
  'PRINT INSTR(-1,"A","A")', 'PRINT INSTR(256,"A","A")', 'PRINT INSTR(1,1,"A","A")', 'PRINT INSTR("A","A"', 'PRINT INSTR', 'PRINT MID$("AB","A",1)', 'PRINT SIN(1,2)', 'DIM A(3,3):PRINT A(1,"A")', 'PRINT A("A",1)', 'PRINT A(1,"A",1)')
P('instr_strings', ['10 DIM A$(3):A$(1)="ONE,TWO,THREE":A$(2)=","', '20 P=1', '30 Q=INSTR(P,A$(1),A$(2)):IF Q=0 THEN PRINT MID$(A$(1),P):END', '40 PRINT MID$(A$(1),P,Q-P):P=Q+LEN(A$(2)):GOTO 30'], 'LIST')
# ---- WHILE and WEND
P('while_', ['10 WHILE I<3:I=I+1:PRINT I;:WEND:PRINT "OUT"', '20 WHILE J<2', '30 K=0:J=J+1', '40 WHILE K<J:K=K+.5:PRINT J;K;:WEND', '50 WEND', '60 PRINT "END"'], 'LIST', 'WHILE X<4:X=X+1:PRINT X;:WEND')
P('while_skip', ['10 WHILE 0:PRINT "N":WHILE 1', '20 REM WEND "', '30 DATA WEND,"WEND:', '40 PRINT "WEND";:WEND:PRINT "N"', '50 WEND:PRINT "Y":PRINT 1/0', '60 PRINT "N"'], 'PRINT CHR$(137):WHILE 0:PRINT "N,":WEND:PRINT 5',
  'WHILE 0:PRINT 1', 'WEND', 'WHILE "A"', 'WHILE')
P('while_we', ['10 WHILE 0', '20 PRINT 1:REM WEND'], 'CONT', '10 GOSUB 30', '20 END', '30 WEND', 'RUN', '5 WHILE A=0', 'RUN', '30 A=1:RETURN', '15 PRINT A:WEND:PRINT "Z"', 'RUN')
P('while_mixed', ['10 FOR I=1 TO 3:WHILE A<I:A=A+1:PRINT A;:IF A=2 THEN 30', '20 WEND', '30 NEXT:PRINT "N"', '40 A=0:WHILE A<3:A=A+1:FOR J=1 TO 9:IF J=A THEN 60', '50 NEXT', '60 PRINT J;:WEND:PRINT "W":A=0', '70 FOR J=1 TO 2:WHILE A<5:A=A+1:GOTO 80',
  '80 PRINT A;:NEXT J:GOSUB 90:END', '90 WHILE A<9:A=A+1:RETURN'])
P('while_left', ['10 A=A+1:WHILE A<99:WHILE A<98:GOTO 10', '20 PRINT "N"', '30 WEND:PRINT A:A=A+1:WEND:PRINT "OUT"'], 'PRINT A')
P('while_full', ['10 A=A+1:PRINT A;:WHILE 1:GOSUB 10'], 'PRINT A')
P('while_else', ['10 WHILE A<4:A=A+1:IF A=2 THEN WEND ELSE PRINT A;:WEND', '20 PRINT "X"', '30 IF 1 THEN WHILE A:A=A-1:WEND:PRINT "OK" ELSE PRINT "N"'])
T('dec_swap', 'A=1.5:B=2:SWAP A,B:PRINT A;B')
T('dec_on', '10 ON 2.5 GOTO 20,30', '20 PRINT 20:END', '30 PRINT 30', 'RUN')

# GOTO remembers where it found a line in a table of 128 places, by the low seven bits of the line's
# number. Here a GOTO goes to every one of those places, and then every operator is used.
T('dec_goto_places', *['%d GOTO %d' % (n, n + 1) for n in range(1, 256)],
  '256 PRINT 1+2*3-4/2;7 MOD 3;1 AND 3 OR 4 XOR 1;NOT 0;(1<2)+(2=2)+(3>2)+(1<=1)+(1>=1)+(1<>2)',
  '257 PRINT LEN("AB");ASC("A");VAL("2.5");ABS(-1);SGN(-2);CHR$(66);STR$(3);LEFT$("AB",1);"A"+"B";-(2)',
  'RUN')


# =========================================================================== whole and decimal
def forced(line):
    """The line with every whole number in an expression written as a decimal number."""
    m = re.match(r'(\d+ )(.*)', line)
    head, rest = (m.group(1), m.group(2)) if m else ('', line)
    out, at = '', 0
    for n in re.finditer(r'(?<![A-Z0-9.])\d+', rest):
        before = rest[:n.start()]
        out += rest[at:n.start()]
        if re.search(r'(THEN|GOTO|GOSUB) ?$', before):
            out += n.group()
        else:
            out += '(%s+.5-.5)' % n.group()
        at = n.end()
    return head + out + rest[at:]


def both_tests(count, seed, have):
    """(name, keys as typed, keys with decimal numbers) for random programs."""
    out = []
    for i in range(count):
        for kind, make in (('expr', test_basic.random_expressions), ('prog', test_basic.random_program)):
            r = random.Random('%d both %s %d' % (seed, kind, i))
            lines = make(r, have).decode('latin-1').split('\r')[:-1]
            changed = [forced(l) for l in lines]
            if any(len(l) > ref_fbasic.LINE_MAX for l in changed):
                continue
            out.append(('both_%s_%d_%03d' % (kind, seed, i), lines, changed))
    return out


def after_run(out):
    """What a run printed: everything after the first RUN or PRINT line it echoes, up to a LIST
    (which shows the numbers as they were typed)."""
    out = out.split(b'OK\r\nLIST\r\n')[0]
    i = out.find(b'\r\nRUN\r\n')
    if i >= 0:
        return out[i + 7:]
    i = out.find(b'\r\nPRINT ')
    return out[out.find(b'\r\n', i + 2):] if i >= 0 else out


def outputs(keys_lines, harness):
    keys = test_basic.keys_of(keys_lines)
    return harness.run(keys) if harness else ref_fbasic.run(keys)


def check_both(args, have):
    passed = failed = 0
    for name, plain, changed in both_tests(args.random, args.seed, have):
        if not name.startswith(args.only):
            continue
        if any(ref_fbasic.crunched_size(ref_fbasic.tokenise(l.encode('latin-1'), ref_fbasic.ALL_KEYWORDS))
               > ref_fbasic.TEXT_MAX for l in changed):
            continue
        harness = None if args.ref else harness_basic
        if any(l.startswith('PRINT ') for l in plain):          # expressions: line by line
            a = [after_run(outputs([l], harness)) for l in plain]
            b = [after_run(outputs([l], harness)) for l in changed]
        else:
            a, b = after_run(outputs(plain, harness)), after_run(outputs(changed, harness))
        if a == b:
            passed += 1
            continue
        failed += 1
        print('FAIL %s: whole and decimal numbers print differently' % name)
        print('  plain    %r\n  decimal  %r' % (plain, changed))
        print('  printed  %r\n  and      %r' % (a, b))
    print('whole against decimal: %d passed, %d failed' % (passed, failed))
    return failed


def main():
    import argparse
    ap = argparse.ArgumentParser(add_help=False)
    ap.add_argument('--ref', action='store_true')
    ap.add_argument('--only', default='')
    ap.add_argument('--random', type=int, default=25)
    ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('--part', default='1/1')
    args, _ = ap.parse_known_args()
    k, n = map(int, args.part.split('/'))
    random_tests, all_both = test_basic.random_tests, both_tests
    test_basic.TESTS[:] = test_basic.TESTS[k - 1::n]
    test_basic.random_tests = lambda *a: random_tests(*a)[k - 1::n]
    globals()['both_tests'] = lambda *a: list(all_both(*a))[k - 1::n]
    failed = check_both(args, test_basic.read_have())
    sys.argv = [a for i, a in enumerate(sys.argv) if a != '--part' and sys.argv[i - 1] != '--part']
    try:
        test_basic.main()
    except SystemExit as e:
        sys.exit(1 if failed or e.code else 0)


if __name__ == '__main__':
    main()
