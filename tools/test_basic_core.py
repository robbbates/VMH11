#!/usr/bin/env python3
"""Compare the BASIC in basic.bin with the reference, tools/ref_basic.py.

    python3 tools/test_basic_core.py [--ref] [--only NAME] [--random N] [--seed S] [-v]
    python3 tools/test_basic_core.py --programs [--only NAME] [-v]

tools/basic_have.txt lists the keywords the ROM has. A test that needs one it has not is
skipped. Besides keywords, four things are told from what a test types:
    a $ variable or a joined or compared string   needs LEN   (step 3)
    anything that ends in a TM error              needs LEN   (no type checking without strings)
    an array                                      needs DIM   (step 2)
    LIST with a line number                       needs GOSUB (step 2)
    a name of two characters                      needs NAME2 (not in the ROM)

--ref runs only the reference and reports crashes and tests that do not end.
--only takes the start of a name: s1, s2_for, rnd_prog.
--random is how many sessions of each random kind to make (default 25).
--programs runs only the programs in banks/languages/basic/programs/, each pasted in and run with fixed input.
"""
import argparse
import os
import random
import sys
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import places                                             # noqa: E402
import ref_basic                                                                  # noqa: E402

TESTS = []      # (name, keys, timed)
CC, BS, DEL = '\x03', '\x08', '\x7f'


def keys_of(lines):
    """Each str is a line, with Enter added. bytes are typed as they are."""
    return b''.join(l if isinstance(l, bytes) else l.encode('latin-1') + b'\r' for l in lines)


def T(name, *lines, timed=()):
    TESTS.append((name, keys_of(lines), tuple(timed)))


def P(name, program, *after, run='RUN'):
    """A program, then RUN, then more lines."""
    T(name, *program, run, *after)


def broken(name, program, more, then=b'', run='RUN', again=()):
    """Run a program and press Ctrl-C `more` characters after RUN's own line. `then` is typed
    straight after the Ctrl-C, as timed keys, so that nothing typed waits while it runs.
    `again` is more (characters after the first Ctrl-C point, keys) pairs."""
    n = len(ref_basic.run(keys_of(program))) + len(run) + 2 + more
    timed = [(n, b'\x03' + then)] + [(n + d, k) for d, k in again]
    T(name, *program, run, timed=timed)


# =========================================================================== step 1
def step1():
    # ---- the typing and the line editor
    T('s1_edit_empty_session')
    T('s1_edit_empty_line', '', '   ', 'PRINT 1')
    T('s1_edit_backspace', 'PRINT 12' + BS + '3')
    T('s1_edit_delete', 'PRINT 12' + DEL + DEL + '45')
    T('s1_edit_backspace_empty', BS + BS + DEL + 'PRINT 1')
    T('s1_edit_backspace_all', 'ABC' + BS * 5 + 'PRINT 2')
    T('s1_edit_ctrlc', b'PRINT 1\x03', 'PRINT 2')
    T('s1_edit_ctrlc_empty', b'\x03\x03', 'PRINT 2')
    T('s1_edit_lf_ignored', b'PRINT 1\r\nPRINT 2\r\n')
    T('s1_edit_control_ignored', b'PR\x01\x02\tINT\x1b 3\x00\x80\xff\r')
    T('s1_edit_long_line', 'PRINT "' + 'x' * 260 + '"', 'PRINT 1')
    T('s1_edit_250', 'PRINT "' + 'y' * 242 + '"', 'PRINT 2')
    T('s1_edit_251', 'PRINT "' + 'y' * 243 + '"', 'PRINT 2')
    T('s1_edit_long_backspace', 'PRINT "' + 'z' * 252 + BS + 'qq"')
    T('s1_edit_no_enter', b'PRINT 1')

    # ---- PRINT
    for name, text in [
        ('plain', 'PRINT 5'), ('empty', 'PRINT'), ('question', '?7'), ('two', 'PRINT 5;-6'),
        ('comma', 'PRINT 1,2,3'), ('comma_neg', 'PRINT -1,-22,-333,-4444,5,6,7'),
        ('comma_first', 'PRINT ,1'), ('commas', 'PRINT 1,,2'), ('trail_semi', 'PRINT 1;'),
        ('trail_comma', 'PRINT 1,'), ('only_semi', 'PRINT ;'), ('only_comma', 'PRINT ,'),
        ('string', 'PRINT "Hello, World"'), ('string_empty', 'PRINT ""'),
        ('string_open', 'PRINT "no end   '), ('strings_side', 'PRINT "A""B"'),
        ('string_num', 'PRINT "N=";5;"."'), ('side_by_side', 'PRINT 1"x"2'),
        ('spaced_numbers', 'PRINT 1 2'), ('brackets_side', 'PRINT (1)(2)'),
        ('col14', 'PRINT "1234567890123",1'), ('col_14_exact', 'PRINT "12345678901234",1'),
        ('col_13', 'PRINT "123456789012",1'), ('wrap_col', 'PRINT "' + 'a' * 200 + '";:PRINT "' + 'b' * 55 + '",1'),
        ('zero', 'PRINT 0;-0'), ('colon_after', 'PRINT 1:PRINT 2'), ('empty_stmts', ':PRINT 1::PRINT 2:'),
        ('only_colon', ':'), ('case', 'print "MiXed";1'),
    ]:
        T('s1_print_' + name, text)
    T('s1_print_semi_then_ok', 'PRINT 5;', 'PRINT 6')
    T('s1_print_semi_cont_col', 'PRINT "abc";:PRINT ,"x"')

    # ---- numbers and arithmetic
    for name, expr in [
        ('max', '32767'), ('over', '32768'), ('neg_max', '-32768'), ('65535', '65535'),
        ('65536', '65536'), ('long', '123456789'), ('40000', '40000'),
        ('wrap_add', '32767+1'), ('wrap_sub', '-32768-1'), ('wrap_mul', '200*200'),
        ('wrap_mul2', '-32768*-1'), ('wrap_mul3', '32767*32767'), ('mul_neg', '-7*6'),
        ('neg_min', '-(-32768)'), ('div', '7/2'), ('div_neg', '-7/2'), ('div_neg2', '7/-2'),
        ('div_neg3', '-7/-2'), ('div_min', '-32768/-1'), ('div_min2', '-32768/1'),
        ('div_min3', '-32768/2'), ('div_min4', '-32768/-32768'), ('div_small', '1/2'),
        ('div_big', '32767/-32768'), ('div_u', '65535/1'), ('chain', '100/7/2'),
        ('chain_sub', '10-4-3'), ('prec', '2+3*4'), ('prec2', '2*3+4'), ('prec3', '20-10/2'),
        ('brackets', '(2+3)*4'), ('nest', '((((((((1+2))))))))*(((3)))'),
        ('deep', '(' * 30 + '1' + '+1)' * 30), ('minus', '-5'), ('minus2', '--5'),
        ('minus3', '---5'), ('minus_bracket', '-(2+3)*4'), ('minus_tight', '-2*-3'),
        ('plus_minus', '5+-3'), ('minus_minus', '5--3'), ('mixed', '1000*33-7/3+2'),
    ]:
        T('s1_num_' + name, 'PRINT ' + expr)
    for name, expr in [
        ('eq', '1=1'), ('ne', '1<>1'), ('lt', '-1<1'), ('gt', '-1>1'), ('le', '2<=2'),
        ('ge', '2>=3'), ('signed', '32767>-32768'), ('unsigned_is_signed', '65535<0'),
        ('chain', '1<2<3'), ('chain2', '3>2>1'), ('arith', '1+1=2'), ('arith2', '2=1+1'),
        ('mul', '(1=1)*5'), ('far', '-32768<32767'), ('far2', '30000>-30000'),
        ('spaced', '1< =2'),
    ]:
        T('s1_cmp_' + name, 'PRINT ' + expr)

    # ---- variables and LET
    T('s1_let_basic', 'A=5', 'PRINT A', 'LET B=A*3', 'PRINT B;A')
    T('s1_let_zero', 'PRINT A;Z')
    T('s1_let_all', 'A=1:B=2:Z=26:M=13', 'PRINT A;B;M;Z')
    T('s1_let_self', 'A=1:A=A+A:A=A*A:PRINT A')
    T('s1_let_lower', 'a=4', 'PRINT A;a')
    T('s1_let_spaces', '  LET    A   =   1  ', 'PRINT   A')
    T('s1_let_side', 'A=1:B=2', 'PRINT A"x"B')
    T('s1_let_neg', 'A=-32768', 'PRINT A;-A;A-1')

    # ---- storing, listing, running
    P('s1_prog_hello', ['10 PRINT "HI"'])
    P('s1_prog_order', ['30 PRINT 3', '10 PRINT 1', '20 PRINT 2'], 'LIST')
    P('s1_prog_replace', ['10 PRINT 1', '10 PRINT 2'], 'LIST')
    P('s1_prog_delete', ['10 PRINT 1', '20 PRINT 2', '10'], 'LIST')
    P('s1_prog_delete_missing', ['10 PRINT 1', '20', '5   '], 'LIST')
    P('s1_prog_delete_all', ['10 PRINT 1', '10'], 'LIST')
    P('s1_prog_empty', [], 'LIST')
    P('s1_prog_zero', ['0 PRINT 0', '65535 PRINT 9'], 'LIST')
    P('s1_prog_bignum', ['65537 PRINT 1', '70000 PRINT 2'], 'LIST')
    P('s1_prog_high_order', ['40000 PRINT 2', '200 PRINT 1', '65000 PRINT 3'], 'LIST')
    P('s1_prog_nospace', ['10PRINT1', '  20   PRINT   2'], 'LIST')
    P('s1_prog_middle', ['10 PRINT 1', '30 PRINT 3', '20 PRINT 2', '30 PRINT 4', '25 PRINT 5'], 'LIST')
    P('s1_prog_shrink', ['10 PRINT "a long line indeed here"', '20 PRINT 2', '10 ?1'], 'LIST')
    P('s1_prog_grow', ['10 ?1', '20 PRINT 2', '10 PRINT "a long line indeed here"'], 'LIST')
    T('s1_prog_store_clears', 'A=5', '10 PRINT A', 'PRINT A')
    T('s1_prog_delete_clears', 'A=5', '10', 'PRINT A')
    P('s1_prog_run_clears', ['10 PRINT A', '20 A=7'], 'PRINT A', 'RUN', 'PRINT A')
    P('s1_prog_run_line', ['10 PRINT 1', '20 PRINT 2', '30 PRINT 3'], run='RUN 20')
    P('s1_prog_run_expr', ['10 PRINT 1', '20 PRINT 2'], run='RUN 10+10')
    P('s1_prog_run_bad', ['10 PRINT 1'], 'PRINT 2', run='RUN 15')
    T('s1_prog_run_bad_empty', 'RUN 10')
    T('s1_prog_run_empty', 'RUN')
    P('s1_prog_run_in', ['10 PRINT A', '20 A=A+1', '30 IF A<2 THEN 10', '40 IF B THEN END', '50 PRINT "x"'])
    P('s1_prog_new', ['10 PRINT 1', 'A=3'], 'NEW', 'LIST', 'PRINT A', 'RUN')
    P('s1_prog_new_inside', ['10 PRINT 1:NEW:PRINT 2', '20 PRINT 3'], 'LIST')
    P('s1_prog_clear_inside', ['10 A=1:CLEAR:PRINT A', '20 PRINT 2'])
    T('s1_prog_clear', 'A=1:B=2', 'CLEAR', 'PRINT A;B')
    P('s1_prog_end', ['10 PRINT 1', '20 END', '30 PRINT 2'])
    P('s1_prog_end_mid', ['10 PRINT 1:END:PRINT 2'])
    T('s1_prog_end_direct', 'PRINT 1:END:PRINT 2')
    P('s1_prog_fresh', ['10 PRINT "abc";'])
    P('s1_prog_fresh_end', ['10 PRINT 5,:END'])
    P('s1_prog_list_inside', ['10 PRINT 1', '20 LIST', '30 PRINT 3'])
    P('s1_prog_colon_line', ['10 :', '20 PRINT 1:', '30 ::PRINT 2'], 'LIST')
    P('s1_prog_direct_goto', ['10 PRINT 1', '20 PRINT 2'], 'A=1:GOTO 20', run='PRINT 0')

    # ---- REM and listing
    for name, line in [
        ('spaces', 'fori=1to10:?i;:nexti'), ('words', 'ifa=1thenprint"one":end'),
        ('if_goto', 'IF A THEN 100'), ('if_goto2', 'if a goto100'),
        ('number_forms', 'PRINT 40000;00012;65536;99999'), ('relations', 'IF A<=B THEN A=B>=C<>D<E>F'),
        ('odd', '  PRINT    1  ;  2  '), ('lower_string', 'print "keep  Case and  spaces"'),
        ('open_string', 'print "open ended '), ('question', '?"a";b'),
        ('rem', 'rem  Hello,   World: PRINT 1  '), ('rem_tight', 'remARK'), ('rem_empty', 'REM'),
        ('rem_colon', 'REM: colon'), ('rem_after', 'A=1:rem x = "y'), ('rem_quote', 'REM "a  b" for to'),
        ('word_after_string', 'if a$="x" then print"y"'), ('word_after_bracket', 'IF (A)THEN(B)'),
        ('goto_forms', 'goto10:goto a+1'), ('minus', 'A=-1- -2'), ('junk', 'PRINT @#!{}'),
        ('keyword_in_name', 'TOTAL=1'), ('end_words', 'END:NEW:CLEAR:LIST:RUN'),
        ('spaces_in_words', 'G OTO 10:P RINT'), ('input', 'input"Name? ";a,b'),
        ('semicolons', 'PRINT;;A,,B;'), ('lower_vars', 'let q=z*(y+1)/2'),
    ]:
        T('s1_list_' + name, '10 ' + line, 'LIST')
    P('s1_list_rem_runs', ['10 REM PRINT 1', '20 PRINT 2:REM:PRINT 3', '30 PRINT 4'])
    T('s1_list_direct_rem', 'REM anything at all " : PRINT 1', 'PRINT 1:REM :x')
    T('s1_list_retype', '10 FOR I=1 TO 10:PRINT I;:NEXT I', '20 IF A THEN PRINT "Q":GOTO 10', 'LIST')

    # ---- GOTO and IF
    P('s1_goto_forward', ['10 GOTO 30', '20 PRINT 2', '30 PRINT 3'])
    P('s1_goto_loop', ['10 A=A+1:PRINT A;', '20 IF A<5 THEN GOTO 10'])
    P('s1_goto_expr', ['10 A=20', '20 GOTO A+20', '30 PRINT 3', '40 PRINT 4'])
    P('s1_goto_undefined', ['10 PRINT 1', '20 GOTO 15'])
    T('s1_goto_direct_undefined', 'GOTO 100')
    P('s1_goto_high', ['10 GOTO 40000', '20 PRINT 2', '40000 PRINT "h"'])
    P('s1_goto_negative', ['10 GOTO -25536', '40000 PRINT "h"'])
    P('s1_goto_zero', ['0 A=A+1:PRINT A;', '1 IF A<3 THEN 0'])
    P('s1_goto_self_line', ['10 B=B+1:PRINT B;:IF B<4 THEN 10'])
    P('s1_goto_junk', ['10 GOTO 20 A', '20 PRINT 1'])
    P('s1_if_true', ['10 IF 1 THEN PRINT "y":PRINT "z"', '20 PRINT "n"'])
    P('s1_if_false', ['10 IF 0 THEN PRINT "y":PRINT "z"', '20 PRINT "n"'])
    P('s1_if_negative', ['10 IF -5 THEN PRINT "y"', '20 IF 256 THEN PRINT "w"'])
    P('s1_if_then_num', ['10 IF 2=2 THEN 30', '20 PRINT 2', '30 PRINT 3'])
    P('s1_if_goto', ['10 IF 2=2 GOTO 30', '20 PRINT 2', '30 PRINT 3'])
    P('s1_if_then_goto', ['10 IF 2=2 THEN GOTO 30', '20 PRINT 2', '30 PRINT 3'])
    P('s1_if_false_num', ['10 IF 0 THEN 30', '20 PRINT 2', '30 PRINT 3'])
    P('s1_if_false_bad_target', ['10 IF 0 THEN 999', '20 PRINT 2'])
    P('s1_if_true_bad_target', ['10 IF 1 THEN 999', '20 PRINT 2'])
    P('s1_if_false_junk', ['10 IF 0 THEN )))', '20 PRINT 2'])
    P('s1_if_nested', ['10 IF 1 THEN IF 0 THEN PRINT 1', '20 IF 1 THEN IF 1 THEN PRINT 2'])
    T('s1_if_direct', 'IF 1 THEN PRINT 1', 'IF 0 THEN PRINT 2', 'IF 1 THEN')
    P('s1_if_no_then', ['10 IF 1 PRINT 1'])
    T('s1_if_assign', 'IF 1 THEN A=5:B=6', 'PRINT A;B')

    # ---- INPUT
    def inp(name, stmt, *answers):
        P('s1_input_' + name, ['10 ' + stmt, '20 PRINT A;B;C'], *answers)
    inp('one', 'INPUT A', '42')
    inp('prompt', 'INPUT "How many";A', '3')
    inp('prompt_comma', 'INPUT "N",A', '3')
    inp('prompt_empty', 'INPUT "";A', '3')
    inp('neg', 'INPUT A', '-7')
    inp('spaces', 'INPUT A', '   -  ', '  12   ')
    inp('leading_spaces', 'INPUT A', '   -9   ')
    inp('minus_space', 'INPUT A', '- 9', '9')
    inp('minus_only', 'INPUT A', '-', '1')
    inp('plus', 'INPUT A', '+9', '9')
    inp('empty', 'INPUT A', '')
    inp('only_spaces', 'INPUT A', '    ')
    inp('big', 'INPUT A', '40000')
    inp('huge', 'INPUT A', '-70000')
    inp('min', 'INPUT A', '-32768')
    inp('bad', 'INPUT A', 'x', '5')
    inp('bad_tail', 'INPUT A', '5x', '1 2', '-3')
    inp('bad_prompt', 'INPUT "Q";A', 'no', '1')
    inp('three', 'INPUT A,B,C', '1,2,3')
    inp('three_short', 'INPUT A,B,C', '1', '2', '3')
    inp('three_two', 'INPUT A,B,C', '1,2', '3')
    inp('extra', 'INPUT A,B', '1,2,3,4')
    inp('extra_junk', 'INPUT A', '1,zzz')
    inp('empties', 'INPUT A,B,C', ',,')
    inp('trail', 'INPUT A,B', '8,')
    inp('redo_later', 'INPUT A,B,C', '1,2,x', '4,5,6')
    inp('redo_after_more', 'INPUT A,B,C', '1', 'x', '4,5,6')
    inp('redo_keeps', 'INPUT A,B', '7,y', '', '2')
    inp('then_stmt', 'INPUT A:PRINT A*2', '21')
    inp('edit', 'INPUT A', '19' + BS + '2')
    inp('quote', 'INPUT A', '"5"', '5')
    P('s1_input_ctrlc', ['10 INPUT A', '20 PRINT 9'], b'12\x03', 'PRINT A')
    P('s1_input_ctrlc_second', ['10 INPUT A,B', '20 PRINT 9'], '1', b'\x03', 'PRINT A;B')
    T('s1_input_direct', 'INPUT A:PRINT A+1', '4')
    T('s1_input_direct_ctrlc', 'INPUT A', b'\x03', 'PRINT 1')
    P('s1_input_loop', ['10 INPUT A', '20 IF A THEN PRINT A*A:GOTO 10', '30 PRINT "bye"'], '3', '200', '0')
    T('s1_input_no_answer', 'INPUT A')

    # ---- errors
    for name, text in [
        ('sn_paren', 'PRINT (1'), ('sn_close', 'PRINT 1)'), ('sn_op', 'PRINT 1+'), ('sn_stmt', '+1'),
        ('sn_string_stmt', '"A"'), ('sn_let_no_eq', 'A+5'), ('sn_let_num', 'LET 5=1'), ('sn_let_empty', 'A='),
        ('sn_after', 'A=1)'), ('sn_after_print_ok', 'PRINT 1;)'), ('sn_then', 'THEN'), ('sn_goto', 'GOTO'),
        ('sn_colon_junk', 'PRINT 1:)'), ('sn_end', 'END 1'), ('sn_new', 'NEW 1'), ('sn_clear', 'CLEAR 1'),
        ('sn_list', 'LIST A'), ('sn_empty_brackets', 'PRINT ()'), ('sn_at', 'PRINT @'),
        ('sn_rel', 'PRINT 1=<2'), ('sn_rel2', 'PRINT 1=>2'),
        ('div0', 'PRINT 1/0'), ('div0_expr', 'PRINT 5/(2-2)'), ('div0_partial', 'PRINT 1;2;3/0;4'),
        ('div0_first', 'PRINT 1/0+)'), ('after_output', 'PRINT "x";:PRINT 1/0'),
        ('ul', 'GOTO 7'),
    ]:
        T('s1_error_' + name, text, 'PRINT 8')
    P('s1_error_in_line', ['10 PRINT 1', '20 PRINT 1/0', '30 PRINT 3'])
    P('s1_error_in_65535', ['65535 A=1/0'])
    P('s1_error_in_0', ['0 )'])
    P('s1_error_partial', ['10 PRINT "v=";1/0'])
    P('s1_error_keeps_vars', ['10 A=3:B=1/0'], 'PRINT A;B')
    T('s1_error_keeps_program', '10 PRINT 1', 'PRINT 1/0', 'LIST')

    # ---- Ctrl-C
    loop = ['10 A=A+1:PRINT A;', '20 GOTO 10']
    for i, more in enumerate((1, 9, 22, 57)):
        broken('s1_break_loop%d' % i, loop, more, b'PRINT A\r')
    broken('s1_break_lines', ['10 PRINT "aaaa"', '20 PRINT "bbbb"', '30 GOTO 10'], 20)
    broken('s1_break_then_run', ['10 PRINT 1;', '20 GOTO 10'], 8, b'LIST\r')
    broken('s1_break_list', ['%d PRINT %d' % (n, n) for n in range(1, 12)], 15, b'PRINT 5\r', run='LIST')
    broken('s1_break_direct_list', ['10 PRINT 1', '20 PRINT 2', '30 PRINT 3'], 3, run='PRINT 1:LIST')
    # The second line is timed too: typed the usual way, its first key can be taken at a look
    # during the first line's run, before the Ctrl-C is due.
    T('s1_break_prompt', 'PRINT 1', timed=[(22, b'\x03PRINT 2\r')])
    T('s1_break_typing', 'PRINT 12345', 'PRINT 2', timed=[(9, b'\x03')])
    T('s1_break_timed_key_first', 'PRINT 1', timed=[(4, b'PRINT 3\r')])


# =========================================================================== step 2
def step2():
    for name, expr in [
        ('mod', '7 MOD 2'), ('mod_neg', '-7 MOD 2'), ('mod_neg2', '7 MOD -2'), ('mod_neg3', '-7 MOD -2'),
        ('mod_min', '-32768 MOD -1'), ('mod_min2', '-32768 MOD 10'), ('mod_zero', '0 MOD 5'),
        ('mod_prec', '10 MOD 3*2'), ('mod_prec2', '10 MOD 3+1'), ('mod_prec3', '2*7 MOD 5'),
        ('mod_chain', '100 MOD 30 MOD 7'), ('and', '12 AND 10'), ('or', '12 OR 3'), ('not', 'NOT 0'),
        ('not2', 'NOT -1'), ('not3', 'NOT 5'), ('not_eq', 'NOT 1=1'), ('not_and', 'NOT 0 AND 5'),
        ('not_not', 'NOT NOT 7'), ('not_plus', 'NOT 0+5'), ('in_plus', '1+NOT 0+5'), ('minus_not', '-NOT 0'),
        ('not_times', '2*NOT 0+1'), ('and_or', '1 OR 2 AND 4'), ('or_and', '(1 OR 2) AND 2'),
        ('cmp_and', '1<2 AND 2<3'), ('cmp_or', '1>2 OR 2=2'), ('neg_and', '-1 AND 32767'),
        ('big_or', '32768 OR 1'),
    ]:
        T('s2_op_' + name, 'PRINT ' + expr)
    T('s2_op_mod_zero_err', 'PRINT 5 MOD 0')
    for name, expr in [
        ('abs', 'ABS(-5);ABS(5);ABS(0)'), ('abs_min', 'ABS(-32768)'), ('abs_expr', 'ABS(3-10)*2'),
        ('sgn', 'SGN(-9);SGN(0);SGN(32767)'), ('sgn_min', 'SGN(-32768)'), ('nested', 'ABS(SGN(-4)*ABS(-6))'),
        ('spaced', 'ABS (-2)'), ('neg_fn', '-ABS(-2)'), ('rnd1', 'RND(1);RND(1)'),
        ('rnd', 'RND(10);RND(10);RND(10);RND(10);RND(10)'), ('rnd_big', 'RND(32767);RND(32767);RND(32767)'),
        ('rnd100', 'RND(100),RND(100),RND(100),RND(100),RND(2),RND(3)'),
    ]:
        T('s2_fn_' + name, 'PRINT ' + expr)
    P('s2_fn_rnd_not_reset', ['10 PRINT RND(1000);'], 'RUN', 'CLEAR', 'RUN')
    for name, expr in [('rnd0', 'RND(0)'), ('rnd_neg', 'RND(-1)')]:
        T('s2_error_fc_' + name, 'PRINT ' + expr)
    T('s2_error_sn_abs', 'PRINT ABS 5')
    T('s2_error_sn_abs_two', 'PRINT ABS(1,2)')

    # ---- GOSUB
    P('s2_gosub_basic', ['10 GOSUB 100:PRINT "back"', '20 END', '100 PRINT "sub":RETURN'])
    P('s2_gosub_nested', ['10 GOSUB 100:PRINT 1', '20 END', '100 GOSUB 200:PRINT 2:RETURN', '200 PRINT 3:RETURN'])
    P('s2_gosub_twice', ['10 GOSUB 100:GOSUB 100:PRINT A', '20 END', '100 A=A+1:RETURN'])
    P('s2_gosub_expr', ['10 A=50:GOSUB A*2', '20 END', '100 PRINT "x":RETURN'])
    P('s2_gosub_in_if', ['10 IF 1 THEN GOSUB 100:PRINT "after"', '20 END', '100 PRINT "in":RETURN'])
    P('s2_gosub_last', ['10 GOTO 30', '20 PRINT "s":RETURN', '30 GOSUB 20'])
    P('s2_gosub_direct', ['100 PRINT "sub":RETURN'], 'GOSUB 100:PRINT "d"', run='PRINT 0')
    P('s2_gosub_recurse', ['10 N=0:GOSUB 100:PRINT N', '20 END', '100 N=N+1:IF N<30 THEN GOSUB 100', '110 RETURN'])
    P('s2_gosub_leave', ['10 GOSUB 100', '20 PRINT "no"', '100 PRINT "stays":END'])
    P('s2_gosub_om', ['10 A=A+1:GOSUB 10'], 'PRINT A>40 AND A<60')
    P('s2_gosub_ul', ['10 GOSUB 99'])
    P('s2_gosub_rg', ['10 PRINT 1:RETURN'])
    P('s2_gosub_rg_twice', ['10 GOSUB 30', '20 RETURN', '30 RETURN'])
    T('s2_gosub_rg_direct', 'RETURN')

    # ---- FOR NEXT
    def loop(name, head, tail='NEXT', body='PRINT I;'):
        P('s2_for_' + name, ['10 %s:%s:%s' % (head, body, tail), '20 PRINT:PRINT I'])
    loop('simple', 'FOR I=1 TO 5')
    loop('name', 'FOR I=1 TO 3', 'NEXT I')
    loop('step', 'FOR I=1 TO 10 STEP 3')
    loop('down', 'FOR I=5 TO 1 STEP -1')
    loop('once', 'FOR I=5 TO 1')
    loop('once_down', 'FOR I=1 TO 5 STEP -2')
    loop('equal', 'FOR I=3 TO 3')
    loop('neg', 'FOR I=-3 TO -1')
    loop('end_32767', 'FOR I=32765 TO 32767')
    loop('end_min', 'FOR I=-32766 TO -32768 STEP -1')
    loop('over', 'FOR I=32000 TO 32767 STEP 500')
    loop('under', 'FOR I=-32000 TO -32768 STEP -500')
    loop('bigstep', 'FOR I=-30000 TO 30000 STEP 20000')
    loop('exprs', 'A=2:FOR I=A TO A*A+1 STEP A-1')
    loop('limit_uses_var', 'I=5:FOR I=1 TO I+2')
    P('s2_for_limit_fixed', ['10 N=3:S=1:FOR I=1 TO N STEP S', '20 N=10:S=5:PRINT I;:NEXT'])
    P('s2_for_step0', ['10 FOR I=1 TO 1 STEP 0:A=A+1:PRINT A;', '20 IF A<4 THEN NEXT', '30 PRINT I'])
    P('s2_for_change_var', ['10 FOR I=1 TO 10:PRINT I;:I=I+3:NEXT'])
    P('s2_for_lines', ['10 FOR I=1 TO 3', '20 PRINT I', '30 NEXT I', '40 PRINT "done";I'])
    P('s2_for_nested', ['10 FOR I=1 TO 3:FOR J=1 TO 2:PRINT I*10+J;:NEXT J:NEXT I', '20 PRINT I;J'])
    P('s2_for_nested_list', ['10 FOR I=1 TO 3:FOR J=1 TO 2:PRINT I;J;:NEXT J,I:PRINT "end"'])
    P('s2_for_nested_noname', ['10 FOR I=1 TO 2:FOR J=1 TO 2:PRINT I;J;:NEXT:NEXT'])
    P('s2_for_three', ['10 FOR I=1 TO 2:FOR J=1 TO 2:FOR K=1 TO 2:PRINT I*100+J*10+K;:NEXT K,J,I'])
    P('s2_for_next_outer', ['10 FOR I=1 TO 3:FOR J=1 TO 9:PRINT J;:NEXT I', '20 NEXT J'])
    P('s2_for_restart', ['10 FOR I=1 TO 5:A=A+1:IF A<3 THEN 10', '20 PRINT I;A;:NEXT I', '30 NEXT I'])
    P('s2_for_restart_drops_inner', ['10 FOR I=1 TO 2', '20 FOR J=1 TO 2', '30 A=A+1:IF A=1 THEN 10', '40 NEXT J,I', '50 PRINT A', '60 NEXT J'])
    P('s2_for_jump_out', ['10 FOR I=1 TO 100:IF I<4 THEN NEXT', '20 PRINT I', '30 FOR I=1 TO 2:PRINT I;:NEXT'])
    P('s2_for_many_jumps', ['10 A=A+1:FOR I=1 TO 2:IF A<40 THEN 10', '20 PRINT A'])
    P('s2_for_om', ['10 FOR A=1 TO 2:FOR B=1 TO 2:FOR C=1 TO 2:FOR D=1 TO 2:FOR E=1 TO 2:FOR F=1 TO 2',
                    '20 FOR G=1 TO 2:FOR H=1 TO 2:FOR I=1 TO 2:FOR J=1 TO 2:FOR K=1 TO 2:FOR L=1 TO 2',
                    '30 FOR M=1 TO 2:FOR N=1 TO 2:FOR O=1 TO 2:FOR P=1 TO 2:FOR Q=1 TO 2:FOR R=1 TO 2',
                    '40 FOR S=1 TO 2:FOR T=1 TO 2:FOR U=1 TO 2:FOR V=1 TO 2:FOR W=1 TO 2:FOR X=1 TO 2',
                    '50 FOR Y=1 TO 2:FOR Z=1 TO 2:PRINT "not here"'])
    P('s2_for_in_sub', ['10 FOR I=1 TO 3:GOSUB 100:NEXT I', '20 END', '100 FOR J=1 TO 2:PRINT I;J;:NEXT J:RETURN'])
    P('s2_for_same_in_sub', ['10 FOR I=1 TO 3:GOSUB 100:PRINT "r";:NEXT I', '20 END', '100 FOR I=7 TO 8:NEXT:RETURN'])
    P('s2_for_return_drops', ['10 FOR I=1 TO 2:GOSUB 100:NEXT I', '20 PRINT J:END', '100 FOR J=1 TO 9:RETURN'])
    P('s2_for_return_then_nf', ['10 GOSUB 100', '20 NEXT J', '100 FOR J=1 TO 9:RETURN'])
    P('s2_for_nf_in_sub', ['10 FOR I=1 TO 2:GOSUB 100', '100 NEXT I'])
    P('s2_for_nf_in_sub_noname', ['10 FOR I=1 TO 2:GOSUB 100', '100 NEXT'])
    P('s2_for_nf', ['10 NEXT'])
    P('s2_for_nf_name', ['10 FOR I=1 TO 2:NEXT J'])
    P('s2_for_nf_after', ['10 FOR I=1 TO 1:NEXT:NEXT'])
    T('s2_for_direct', 'FOR I=1 TO 4:PRINT I;:NEXT', 'PRINT I')
    T('s2_for_direct_nested', 'FOR I=1 TO 2:FOR J=1 TO 2:PRINT I+J;:NEXT J,I')
    P('s2_for_sn_array', ['10 FOR A(1)=1 TO 2'])
    P('s2_for_sn_no_to', ['10 FOR I=1'])
    P('s2_for_list', ['10 for i=10to1step-1:nexti'], 'LIST', run='PRINT 0')

    # ---- arrays
    P('s2_dim_basic', ['10 DIM A(5):FOR I=0 TO 5:A(I)=I*I:NEXT', '20 FOR I=0 TO 5:PRINT A(I);:NEXT'])
    T('s2_dim_auto', 'PRINT A(0);A(10)', 'A(10)=5', 'PRINT A(10)')
    T('s2_dim_auto_bs', 'PRINT A(11)')
    T('s2_dim_auto_then_dim', 'A(1)=1', 'DIM A(5)')
    T('s2_dim_separate', 'A=1:A(1)=2', 'PRINT A;A(1);A(A)')
    T('s2_dim_two', 'DIM A(3),B(20):B(20)=4:A(3)=B(20)+1:PRINT A(3);B(20)')
    T('s2_dim_zero', 'DIM A(0):A(0)=3:PRINT A(0)', 'PRINT A(1)')
    T('s2_dim_nest', 'DIM A(5):A(1)=2:A(2)=3:A(3)=4:PRINT A(A(A(1)))')
    T('s2_dim_expr', 'N=4:DIM C(N*2):C(N+N)=1:PRINT C(8)')
    T('s2_dim_bs_high', 'DIM A(3):A(4)=1')
    T('s2_dim_bs_neg', 'PRINT A(-1)')
    T('s2_dim_dd', 'DIM A(3)', 'DIM A(3)')
    T('s2_dim_fc', 'DIM A(-1)')
    T('s2_dim_om', 'DIM A(32767)', 'PRINT 1')
    T('s2_dim_clear', 'DIM A(3):A(1)=7', 'CLEAR', 'DIM A(20):PRINT A(1);A(20)')
    T('s2_dim_clear_store', 'A(1)=7', '10 REM', 'PRINT A(1)')
    P('s2_dim_in_program', ['10 DIM A(3)', '20 A(3)=9:PRINT A(3)'], 'PRINT A(3)', 'RUN')
    P('s2_dim_input', ['10 INPUT I,A(I),A(I+1)', '20 PRINT I;A(2);A(3)'], '2,5,6')
    P('s2_dim_next_value', ['10 DIM A(2):A(1)=3:FOR I=A(1) TO A(1)+2:PRINT I;:NEXT'])
    T('s2_dim_sn', 'DIM A')

    # ---- STOP and CONT
    P('s2_stop_cont', ['10 PRINT 1', '20 STOP', '30 PRINT 3'], 'PRINT "d"', 'CONT')
    P('s2_stop_mid', ['10 A=1:STOP:PRINT A', '20 PRINT 2'], 'A=5', 'CONT')
    P('s2_stop_last', ['10 PRINT 1:STOP'], 'CONT', 'CONT')
    P('s2_stop_twice', ['10 STOP:PRINT 1:STOP:PRINT 2'], 'CONT', 'CONT')
    P('s2_stop_in_sub', ['10 GOSUB 100:PRINT "r"', '20 END', '100 STOP', '110 RETURN'], 'CONT')
    P('s2_stop_in_for', ['10 FOR I=1 TO 3:PRINT I:STOP:NEXT'], 'CONT', 'PRINT I', 'CONT', 'CONT')
    P('s2_stop_after_if', ['10 IF 1 THEN STOP:PRINT "then"', '20 PRINT "next"'], 'CONT')
    P('s2_stop_partial', ['10 PRINT "ab";:STOP', '20 PRINT "c"'], 'CONT')
    T('s2_stop_direct', 'PRINT 1:STOP:PRINT 2', 'CONT')
    T('s2_cont_nothing', 'CONT')
    P('s2_cont_after_end', ['10 END'], 'CONT')
    P('s2_cont_after_store', ['10 STOP'], '20 PRINT 1', 'CONT')
    P('s2_cont_after_delete', ['10 STOP', '20 END'], '20', 'CONT')
    P('s2_cont_after_clear', ['10 STOP'], 'CLEAR', 'CONT')
    P('s2_cont_after_new', ['10 STOP'], 'NEW', 'CONT')
    P('s2_cont_after_error', ['10 STOP'], 'PRINT 1/0', 'CONT')
    P('s2_cont_after_run', ['10 IF A=0 THEN END', '20 STOP'], 'RUN', 'CONT', run='PRINT 0')
    P('s2_cont_error_in_line', ['10 STOP', '20 PRINT 1/0'], 'CONT', 'CONT')
    P('s2_cont_in_program', ['10 CONT'])
    broken('s2_break_cont', ['10 FOR I=1 TO 30:PRINT I;:NEXT'], 12, b'PRINT "at";I\rCONT\r')
    broken('s2_break_cont_lines', ['10 FOR I=1 TO 8', '20 PRINT "line";I', '30 NEXT'], 25, b'CONT\r')
    broken('s2_break_cont_sub', ['10 FOR I=1 TO 9:GOSUB 100:NEXT:END', '100 PRINT "s";I:RETURN'], 17, b'CONT\r')
    broken('s2_break_twice', ['10 FOR I=1 TO 40:PRINT I;:NEXT'], 10, b'CONT\r', again=[(50, b'\x03CONT\r')])

    # ---- LIST ranges
    prog = ['10 A=1', '20 B=2', '30 C=3', '40 D=4']
    for name, what in [('one', '20'), ('both', '20-30'), ('upto', '-20'), ('from', '30-'), ('dash', '-'),
                       ('none', '25'), ('between', '15-35'), ('backwards', '30-20'), ('over', '50-'),
                       ('all_num', '0-65535'), ('spaced', ' 20 - 30 ')]:
        T('s2_list_' + name, *prog, 'LIST ' + what)
    T('s2_list_sn', *prog, 'LIST 10,20')
    P('s2_list_in_program', ['10 LIST 20-', '20 PRINT "x"'])


# =========================================================================== step 3
def step3():
    def s(name, *lines):
        T('s3_str_' + name, *lines)
    s('assign', 'A$="Hello"', 'PRINT A$;A$')
    s('empty', 'PRINT "[";A$;"]";LEN(A$)')
    s('let', 'LET B$="x":PRINT B$')
    s('four_things', 'A=1:A$="s":A(1)=2', 'PRINT A;A$;A(1)')
    s('join', 'A$="ab":B$=A$+"cd"+A$', 'PRINT B$')
    s('join_self', 'A$="ab":A$=A$+A$:A$=A$+A$:PRINT A$;LEN(A$)')
    s('copy', 'A$="one":B$=A$:A$="two":PRINT A$;B$')
    s('clear', 'A$="x"', 'CLEAR', 'PRINT "[";A$;"]"')
    s('comma', 'A$="ab":PRINT A$,A$')
    s('lower', 'a$="MiXeD case":PRINT a$')
    s('list', '10 a$="lower":b$=a$+"Q"', 'LIST')
    for name, expr in [
        ('eq', '"A"="A"'), ('ne', '"A"<>"A"'), ('lt', '"A"<"B"'), ('shorter', '"AB"<"ABC"'),
        ('longer', '"ABC">"AB"'), ('case', '"a">"A"'), ('empty', '""<"A"'), ('empty_eq', '""=""'),
        ('le', '"B"<="A"'), ('ge', '"B">="B"'), ('first', '"AZ"<"B"'), ('plus', '"A"+"B"="AB"'),
        ('digits', '"10"<"9"'), ('space', '"A "="A"'),
    ]:
        T('s3_cmp_' + name, 'PRINT ' + expr)
    P('s3_cmp_if', ['10 A$="yes":IF A$="yes" THEN PRINT "ok"', '20 IF A$<>"yes" THEN PRINT "no"'])
    for name, expr in [
        ('len', 'LEN("hello");LEN("")'), ('asc', 'ASC("A");ASC("abc");ASC(" ")'),
        ('chr', 'CHR$(65);CHR$(97);CHR$(321)'), ('chr_neg', 'CHR$(-191)'),
        ('chr_len', 'LEN(CHR$(0))'), ('chr_cr', '"abc";CHR$(13),"d"'), ('chr_lf', '"ab";CHR$(10),"d"'),
        ('left', '"[";LEFT$("hello",2);"]"'), ('left_all', 'LEFT$("hi",9)'), ('left_zero', 'LEN(LEFT$("hi",0))'),
        ('left_neg', 'LEN(LEFT$("hi",-1))'), ('right', '"[";RIGHT$("hello",2);"]"'), ('right_all', 'RIGHT$("hi",300)'),
        ('right_zero', 'LEN(RIGHT$("hi",0))'), ('right_neg', 'LEN(RIGHT$("hi",-32768))'),
        ('mid', 'MID$("hello",2,3)'), ('mid_rest', 'MID$("hello",3)'), ('mid_past', 'LEN(MID$("hello",9))'),
        ('mid_end', 'MID$("hello",5,10)'), ('mid_zero_len', 'LEN(MID$("hello",2,0))'),
        ('mid_neg_len', 'LEN(MID$("hello",2,-3))'), ('mid_just_past', 'LEN(MID$("hi",3,1))'),
        ('str', '"[";STR$(5);"]";STR$(-6);"]"'), ('str_len', 'LEN(STR$(0));LEN(STR$(-32768))'),
        ('str_join', 'STR$(12)+STR$(34)'), ('val', 'VAL("123")'), ('val_neg', 'VAL("  -45")'),
        ('val_junk', 'VAL("12abc");VAL("abc");VAL("")'), ('val_minus_space', 'VAL("- 5")'),
        ('val_big', 'VAL("40000");VAL("65537")'), ('val_tail_space', 'VAL("7 8")'),
        ('val_str', 'VAL(STR$(-99))+1'), ('nest', 'LEFT$(RIGHT$(MID$("abcdefgh",2,6),4),2)'),
        ('asc_chr', 'ASC(CHR$(200))'), ('len_join', 'LEN("ab"+"cde")*2'),
    ]:
        T('s3_fn_' + name, 'PRINT ' + expr)
    for name, code in [
        ('asc_empty', 'PRINT ASC("")'), ('mid_zero', 'PRINT MID$("a",0)'), ('mid_neg', 'PRINT MID$("a",-1,1)'),
    ]:
        T('s3_error_fc_' + name, code)
    for name, code in [
        ('num_plus', 'PRINT "A"+1'), ('plus_num', 'PRINT 1+"A"'), ('minus', 'PRINT "A"-"B"'),
        ('times', 'PRINT "A"*"B"'), ('neg', 'PRINT -"A"'), ('not', 'PRINT NOT "A"'), ('and', 'PRINT "A" AND "B"'),
        ('cmp', 'PRINT "A"=1'), ('let_num', 'A="x"'), ('let_str', 'A$=1'), ('if', 'IF "A" THEN PRINT 1'),
        ('goto', 'GOTO "10"'), ('len', 'PRINT LEN(5)'), ('chr', 'PRINT CHR$("A")'), ('left', 'PRINT LEFT$(1,1)'),
        ('val', 'PRINT VAL(1)'), ('abs', 'PRINT ABS("1")'), ('index', 'PRINT A("1")'), ('for', 'FOR I="1" TO 2'),
    ]:
        T('s3_error_tm_' + name, code)
    # the eight pages for strings being made are a stack: a + whose left side is in one of
    # them makes its answer there, and frees every page after it
    T('s3_pages_robb', 'PRINT CHR$(33)+(CHR$(65)+CHR$(66)+CHR$(67)+CHR$(68)+CHR$(69)+CHR$(70))')
    T('s3_pages_chain12', 'PRINT CHR$(65)+CHR$(66)+CHR$(67)+CHR$(68)+CHR$(69)+CHR$(70)+CHR$(71)+CHR$(72)+CHR$(73)+CHR$(74)+CHR$(75)+CHR$(76)')
    T('s3_pages_chain_var', 'A$="x":PRINT A$+CHR$(65)+CHR$(66)+CHR$(67)+CHR$(68)+CHR$(69)+CHR$(70)+CHR$(71)+CHR$(72)+CHR$(73)+CHR$(74)+CHR$(75)+CHR$(76)+A$')
    T('s3_pages_chain_brackets', 'PRINT (CHR$(65)+CHR$(66)+CHR$(67)+CHR$(68)+CHR$(69)+CHR$(70)+CHR$(71)+CHR$(72)+CHR$(73)+CHR$(74)+CHR$(75)+CHR$(76))+(CHR$(65)+CHR$(66)+CHR$(67)+CHR$(68)+CHR$(69)+CHR$(70)+CHR$(71)+CHR$(72)+CHR$(73)+CHR$(74)+CHR$(75)+CHR$(76))+"!"')
    T('s3_pages_chain_fn', 'PRINT "a"+MID$(STR$(1),2)+MID$(STR$(22),2)+MID$(STR$(333),2)+MID$(STR$(4444),2)+MID$(STR$(5),2)+MID$(STR$(6),2)')
    T('s3_pages_right_8', 'A$="x":PRINT A$+(A$+(A$+(A$+(A$+(A$+(A$+(A$+(A$))))))))')
    T('s3_pages_right_9_om', 'A$="x":PRINT A$+(A$+(A$+(A$+(A$+(A$+(A$+(A$+(A$+(A$)))))))))', 'PRINT A$+"y"')
    T('s3_pages_fn_8', 'PRINT LEFT$(LEFT$(LEFT$(LEFT$(LEFT$(LEFT$(LEFT$(LEFT$("abcdef",5),5),5),5),5),5),5),5)')
    T('s3_pages_fn_9_om', 'PRINT LEFT$(LEFT$(LEFT$(LEFT$(LEFT$(LEFT$(LEFT$(LEFT$(LEFT$("abcdef",5),5),5),5),5),5),5),5),5)', 'PRINT "ok"+CHR$(33)')
    T('s3_pages_print_many', 'PRINT ' + ';'.join('CHR$(%d)+"."' % (65 + i) for i in range(20)))
    T('s3_pages_print_commas', 'PRINT ' + ','.join('STR$(%d)+CHR$(33)' % i for i in range(12)))
    T('s3_pages_compare', 'IF CHR$(65)+CHR$(66)+CHR$(67)=LEFT$("ABCD",2)+CHR$(67) THEN PRINT "same"',
      'PRINT CHR$(65)+"b"<CHR$(65)+"c";CHR$(66)+CHR$(66)+CHR$(66)>CHR$(66)+CHR$(66)')
    T('s3_pages_loop', '10 FOR I=1 TO 30:A$=A$+CHR$(64+I)+CHR$(33):NEXT', '20 PRINT A$;LEN(A$)', 'RUN')
    T('s3_pages_let_self', 'A$="ab":A$=CHR$(49)+A$+A$+CHR$(50)+A$:PRINT A$')
    T('s3_pages_index', 'DIM A(5):A$="abc":A(LEN(A$+CHR$(65)+CHR$(66)))=7:PRINT A(5);CHR$(48)+CHR$(49)+CHR$(50)')
    T('s3_pages_left_of_fn', 'PRINT LEFT$(CHR$(65)+CHR$(66)+CHR$(67),2)+RIGHT$(CHR$(68)+CHR$(69)+CHR$(70),2)+MID$(CHR$(71)+CHR$(72),2)')
    T('s3_pages_ls_in_place', 'A$="0123456789":PRINT LEN(A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+"12345")',
      'PRINT LEN(A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+A$+"123456")')
    T('s3_pages_inkey', '10 FOR I=1 TO 12:A$=A$+INKEY$+"-":NEXT:PRINT A$', 'RUN')
    T('s5_string', 'PRINT STRING$(5,42);STRING$(0,65);"|";STRING$(1,65);LEN(STRING$(255,32))')
    T('s5_string_join', 'A$=STRING$(3,45)+">"+STRING$(2,33):PRINT A$;LEN(A$)', 'PRINT "["+STRING$(10,61)+"]"')
    T('s5_string_code_wraps', 'PRINT STRING$(2,65+256);ASC(STRING$(1,-191))')
    T('s5_string_fc', 'PRINT STRING$(256,65)', 'PRINT STRING$(-1,65)')
    T('s5_string_tm', 'PRINT STRING$("a",65)', 'PRINT STRING$(3,"a")')
    T('s5_string_sn', 'PRINT STRING$(3)', 'PRINT STRING$(3,65,66)', 'PRINT STRING$ 3')
    T('s5_string_list', '10 a$=string$(3,65):print str$(1);string$(2,48)', 'LIST', 'RUN')
    T('s5_string_ls', 'A$=STRING$(200,65)+STRING$(55,66):PRINT LEN(A$)', 'A$=STRING$(200,65)+STRING$(56,66)')
    P('s5_line_input', ['10 LINE INPUT A$', '20 PRINT "[";A$;"]";LEN(A$)'], '  hello, "world"  , x')
    P('s5_line_input_prompt', ['10 LINE INPUT "Name: ";N$', '20 PRINT N$', '30 LINE INPUT "Again",N$:PRINT N$'], 'a,b', '"q"')
    P('s5_line_input_empty', ['10 A$="x":LINE INPUT A$:PRINT LEN(A$)'], '')
    P('s5_line_input_two', ['10 LINE INPUT A$,B$', '20 PRINT A$:PRINT B$'], 'one,1', 'two,2')
    P('s5_line_input_list', ['10 lineinput"p";a$:line input b$'], '1', '2', run='LIST')
    T('s5_line_input_direct', 'LINE INPUT "? ";Z9$', 'a, b', 'PRINT Z9$')
    T('s5_line_input_sn', 'LINE A$', 'LINE INPUT', 'LINE PRINT 1')
    P('s5_line_input_ctrlc', ['10 LINE INPUT A$', '20 PRINT 2'], 'abc\x03', 'PRINT 3')
    P('s4_input_prompt_join', ['10 A$="who":INPUT "Say "+A$+CHR$(63);B$', '20 PRINT B$'], 'me')
    T('s4_input_prompt_number', 'INPUT "a"="a";B', 'PRINT 1')
    P('s6_tron_gosub', ['10 TRON:GOSUB 100:PRINT 1', '20 FOR I=1 TO 2:NEXT', '30 TROFF:END', '100 RETURN'])
    T('s6_tron_direct', 'TRON', '10 PRINT 5', '20 GOTO 40', '30 PRINT 6', '40 PRINT 7', 'RUN', 'PRINT 1', 'TROFF', 'RUN')
    P('s6_tron_error', ['10 TRON', '20 PRINT 1/0'], 'TROFF')
    P('s6_tron_list', ['10 tron:troff:print"x"'], 'LIST')
    P('s6_tron_new', ['10 TRON'], 'NEW', '10 PRINT 1', 'RUN', 'TROFF', 'RUN')
    T('s3_error_ls', 'A$="x"', 'FOR I=1 TO 7:A$=A$+A$:NEXT:PRINT LEN(A$)', 'A$=A$+A$', 'PRINT LEN(A$)')
    T('s3_error_ls_255', 'A$="abcde":FOR I=1 TO 50:B$=B$+A$:NEXT:PRINT LEN(B$)', 'B$=B$+"123456":PRINT 1')
    T('s3_str_left_loop', 'A$="abcdefghij":FOR I=1 TO 20:B$=B$+A$:NEXT',
      'FOR I=1 TO 30:C$=LEFT$(B$,200):NEXT:PRINT LEN(C$)')
    T('s3_str_eight', 'A$="ab":PRINT LEN(A$+(A$+(A$+(A$+(A$+(A$+(A$+(A$+A$))))))))')
    P('s3_error_in_line', ['10 A$="a"', '20 A$=A$+1'])

    def inp(name, stmt, *answers):
        P('s3_input_' + name, ['10 ' + stmt, '20 PRINT "[";A$;"|";B$;"]";A'], *answers)
    inp('one', 'INPUT A$', 'hello World')
    inp('prompt', 'INPUT "Name";A$', 'Bob')
    inp('lead', 'INPUT A$', '   two words  ')
    inp('comma', 'INPUT A$', 'a,b')
    inp('two', 'INPUT A$,B$', 'a,b')
    inp('two_lines', 'INPUT A$,B$', 'a', 'b')
    inp('quoted', 'INPUT A$,B$', '"a,b",c')
    inp('quoted_lead', 'INPUT A$', '   "  x, y  "')
    inp('quoted_open', 'INPUT A$', '"open, ended')
    inp('quoted_junk', 'INPUT A$,B$', '"a"junk,b')
    inp('inner_quote', 'INPUT A$', 'say "hi"')
    inp('empty', 'INPUT A$', '')
    inp('empties', 'INPUT A$,B$', ',')
    inp('mixed', 'INPUT A,A$', '5,five')
    inp('mixed_redo', 'INPUT A$,A', 'x,y', 'z,3')
    inp('number_text', 'INPUT A$', '-12')
    inp('long', 'INPUT A$', 'q' * 255)

    T('s3_inkey_none_left', 'PRINT "[";INKEY$;"]"')
    T('s3_inkey_takes', 'A$=INKEY$:B$=INKEY$', b'xy', 'PRINT A$;B$')
    T('s3_inkey_len', 'PRINT LEN(INKEY$)', b'zPRINT 1\r')
    P('s3_inkey_wait', ['10 A$=INKEY$:IF A$="" THEN 10', '20 PRINT "got ";A$'], b'k')
    P('s3_inkey_word', ['10 A$=INKEY$:IF A$<>"." THEN B$=B$+A$:GOTO 10', '20 PRINT B$'], b'abc.')
    T('s3_inkey_sn', 'PRINT INKEY$(1)')


# =========================================================================== step 4
def step4():
    for name, prog in [
        ('true', ['10 IF 1 THEN PRINT "t" ELSE PRINT "f"']),
        ('false', ['10 IF 0 THEN PRINT "t" ELSE PRINT "f"']),
        ('rest', ['10 IF 0 THEN PRINT 1:PRINT 2 ELSE PRINT 3:PRINT 4', '20 IF 1 THEN PRINT 5:PRINT 6 ELSE PRINT 7:PRINT 8']),
        ('lines', ['10 IF 0 THEN 30 ELSE 40', '30 PRINT 30:END', '40 PRINT 40']),
        ('line_true', ['10 IF 1 THEN 30 ELSE 40', '30 PRINT 30:END', '40 PRINT 40']),
        ('goto', ['10 IF 0 GOTO 30 ELSE PRINT "e"', '30 PRINT 30']),
        ('nested', ['10 FOR A=0 TO 1:FOR B=0 TO 1', '20 IF A THEN IF B THEN PRINT "ab"; ELSE PRINT "a"; ELSE PRINT "n";', '30 NEXT B,A']),
        ('nested_one', ['10 IF 1 THEN IF 0 THEN PRINT "x" ELSE PRINT "y"', '20 IF 0 THEN IF 1 THEN PRINT "x" ELSE PRINT "y"', '30 PRINT "z"']),
        ('else_if', ['10 FOR A=1 TO 3', '20 IF A=1 THEN PRINT "one" ELSE IF A=2 THEN PRINT "two" ELSE PRINT "many"', '30 NEXT']),
        ('after_goto', ['10 IF 1 THEN GOTO 30 ELSE PRINT "no"', '30 PRINT "yes"']),
        ('print_semi', ['10 IF 1 THEN PRINT "a"; ELSE PRINT "b"', '20 PRINT "c"']),
        ('gosub', ['10 IF 1 THEN GOSUB 100 ELSE PRINT "no"', '20 PRINT "r":END', '100 PRINT "s":RETURN']),
        ('rem', ['10 IF 0 THEN REM x ELSE PRINT "no"', '20 PRINT "y"']),
        ('empty_then', ['10 IF 0 THEN ELSE PRINT "f"', '20 IF 1 THEN ELSE PRINT "n"']),
    ]:
        P('s4_else_' + name, prog)
    T('s4_else_list', '10 ifathenprint1elseprint2', '20 IF A THEN 10 ELSE 20', 'LIST')

    data = ['100 DATA 1,2,3', '110 DATA "a,b", hello , "  q  "', '120 DATA -5,,40000']
    P('s4_data_read', ['10 READ A,B,C:PRINT A;B;C', '20 READ A$,B$,C$:PRINT "[";A$;"|";B$;"|";C$;"]"',
                       '30 READ A,B,C:PRINT A;B;C'] + data)
    P('s4_data_od', ['10 READ A:PRINT A;:GOTO 10', '20 DATA 4,5,6'])
    P('s4_data_od_none', ['10 READ A'])
    T('s4_data_od_direct', 'READ A')
    P('s4_data_restore', ['10 READ A,B:PRINT A;B:RESTORE:READ C:PRINT C', '20 DATA 7,8'])
    P('s4_data_before', ['5 DATA 9', '10 READ A:PRINT A', '20 DATA 10'])
    P('s4_data_run_resets', ['10 READ A:PRINT A', '20 DATA 1,2'], 'RUN', 'READ B:PRINT B', 'CLEAR', 'READ B:PRINT B')
    P('s4_data_store_resets', ['10 DATA 1,2'], 'READ A:PRINT A', '20 REM', 'READ A:PRINT A', run='PRINT 0')
    P('s4_data_after_stmt', ['10 PRINT 1:DATA 5,6', '20 READ A,B:PRINT A;B'])
    P('s4_data_colon', ['10 READ A$:PRINT A$', '20 DATA a:PRINT 9'])
    P('s4_data_case', ['10 READ A$,B$:PRINT A$;B$', '20 data MiXed,  Lower'], 'LIST')
    P('s4_data_empty', ['10 READ A$:PRINT "[";A$;"]":READ A:PRINT A', '20 DATA', '30 DATA'])
    P('s4_data_arrays', ['10 DIM A(4):FOR I=0 TO 4:READ A(I):NEXT', '20 PRINT A(0)+A(4)', '30 DATA 1,2,3,4,5'])
    P('s4_data_str_number', ['10 READ A$:PRINT A$+"!"', '20 DATA 123'])
    P('s4_data_sn', ['10 PRINT 1', '20 READ A', '30 DATA x'])
    P('s4_data_sn_quoted', ['10 READ A', '20 DATA "5"'])
    T('s4_data_direct', '10 DATA 3,4', 'READ A,B:PRINT A*B')
    T('s4_data_list', '10 data   1, 2 ,"x" , lower  ', '20 DATA', 'LIST')

    for v in (-1, 0, 1, 2, 3, 4, 300):
        P('s4_on_goto_%s' % str(v).replace('-', 'm'),
          ['10 A=%d:ON A GOTO 100,200,300:PRINT "none"' % v, '20 END',
           '100 PRINT 1:END', '200 PRINT 2:END', '300 PRINT 3:END'])
        P('s4_on_gosub_%s' % str(v).replace('-', 'm'),
          ['10 A=%d:ON A GOSUB 100,200,300:PRINT "back"' % v, '20 END',
           '100 PRINT 1:RETURN', '200 PRINT 2:RETURN', '300 PRINT 3:RETURN'])
    P('s4_on_ul', ['10 ON 2 GOTO 10,99'])
    P('s4_on_ul_unused', ['10 ON 1 GOTO 20,99', '20 PRINT "ok"'])
    P('s4_on_sn', ['10 ON 1 PRINT 2'])
    P('s4_on_in_word', ['10 ONAGOSUB100:END', '100 RETURN'], 'LIST')

    for name, text in [
        ('tab', 'PRINT "a";TAB(5);"b"'), ('tab_past', 'PRINT "abcdef";TAB(3);"g"'),
        ('tab_exact', 'PRINT "abc";TAB(4);"d"'), ('tab_one', 'PRINT TAB(1);"x";TAB(0);"y"'),
        ('tab_end', 'PRINT TAB(5)'), ('tab_end_semi', 'PRINT TAB(5);:PRINT "x"'),
        ('tab_big', 'PRINT TAB(258);"x"'), ('tab_40', 'PRINT TAB(40);"x";TAB(45);1'),
        ('spc', 'PRINT "a";SPC(3);"b"'), ('spc_zero', 'PRINT SPC(0);"x"'), ('spc_256', 'PRINT SPC(257);"x"'),
        ('spc_neg', 'PRINT SPC(-254);"x"'), ('spc_end', 'PRINT SPC(3)'), ('side', 'PRINT 1 TAB(10) 2 SPC(2) 3'),
        ('tab_comma', 'PRINT TAB(10),"x"'),
    ]:
        T('s4_tab_' + name, text)
    T('s4_tab_list', '10 PRINTTAB(3);SPC(4)"x"', 'LIST')
    T('s4_tab_sn', 'A=TAB(1)')

    T('s4_screen_cls', 'CLS', 'PRINT 1')
    T('s4_screen_cls_col', 'PRINT "ab";:CLS:PRINT ,1')
    T('s4_screen_cls_end', 'PRINT "ab";:CLS')
    T('s4_screen_locate', 'LOCATE 5,10:PRINT "x"')
    T('s4_screen_locate_col', 'LOCATE 1,5:PRINT ,"x"', 'LOCATE 2,1', 'LOCATE 3,7')
    T('s4_screen_locate_tab', 'LOCATE 2,8:PRINT TAB(10);"x"')
    T('s4_screen_locate_big', 'LOCATE 24,80:LOCATE 100,200')

    # CHOICE: 49152 is taken to be free RAM. Change it if the ROM uses that.
    T('s4_mem_poke', 'POKE 49152,7:PRINT PEEK(49152)')
    T('s4_mem_poke_low', 'POKE 49152,511:PRINT PEEK(49152)', 'POKE 49152,-1:PRINT PEEK(49152)')
    T('s4_mem_poke_signed', 'POKE -16384,9:PRINT PEEK(49152)')
    P('s4_mem_loop', ['10 FOR I=0 TO 9:POKE 49152+I,I*30:NEXT', '20 FOR I=0 TO 9:PRINT PEEK(49152+I);:NEXT'])
    T('s4_mem_fre', 'A=FRE(0):PRINT 1')
    T('s4_mem_pause', 'PRINT 1;:PAUSE 0:PAUSE 1:PAUSE 20:PRINT 2')
    T('s4_mem_pause_sn', 'PAUSE')
    broken('s4_break_pause', ['10 PRINT "go":PAUSE 50:PRINT "on"'], 4, b'PRINT 1\r')

    P('s4_name_two', ['10 A1=1:A2=2:AB=3:A=4:B=5', '20 PRINT A1;A2;AB;A;B'])
    P('s4_name_distinct', ['10 X=1:XY=2:XZ=3:X0=4:X9=5', '20 PRINT X;XY;XZ;X0;X9'])
    T('s4_name_string', 'A1$="one":AB$="two":PRINT A1$;AB$')
    T('s4_name_array', 'A1(1)=5:AB(2)=6:PRINT A1(1);AB(2);A(1)')
    T('s4_name_for', 'FOR I1=1 TO 2:FOR IX=1 TO 2:PRINT I1;IX;:NEXT IX,I1')
    T('s4_name_spaced', 'A 1=7:PRINT A1')
    T('s4_name_long', 'ABC=1')
    T('s4_name_long_digit', 'A12=1')
    T('s4_name_keyword', 'TOTAL=1')
    T('s4_name_list', '10 ab=a1+z9', 'LIST')

    T('s4_rnd_seed', 'RANDOMIZE 5:PRINT RND(100);RND(100);RND(100)', 'RANDOMIZE 5:PRINT RND(100)')
    T('s4_rnd_seed_neg', 'RANDOMIZE -1:PRINT RND(32767);RND(32767)')
    T('s4_rnd_default', 'RANDOMIZE 1:PRINT RND(1000);RND(1000)')


# =========================================================================== steps 5 and 6
def step56():
    for name, expr in [('one', '5 XOR 3'), ('prec', '1 OR 2 XOR 3'), ('not', 'NOT 0 XOR 1')]:
        T('s5_xor_' + name, 'PRINT ' + expr)
    T('s5_swap_num', 'A=1:B=2:SWAP A,B:PRINT A;B')
    T('s5_swap_str', 'A$="x":B$="y":SWAP A$,B$:PRINT A$;B$')
    T('s5_swap_tm', 'SWAP A,B$')
    T('s5_sqr_values', 'PRINT SQR(0);SQR(1);SQR(15);SQR(16);SQR(32767)')
    T('s5_sqr_fc', 'PRINT SQR(-1)')
    P('s6_tron_lines', ['10 TRON', '20 PRINT 1:PRINT 2', '30 A=A+1:IF A<2 THEN 20', '40 TROFF', '50 PRINT 3'])


# =========================================================================== where the machine settled it
def over(nums, text):
    """A PRINT line whose crunched text is `text` bytes: a token, `nums` numbers, and semicolons."""
    return 'PRINT ' + ';'.join(['1'] * nums) + ';' * (text - 1 - 3 * nums - (nums - 1))


def settled():
    # ---- a line too long once crunched: 250 bytes of text go, 251 do not
    for n in (249, 250, 251, 252):
        T('s1_om_direct_%d' % n, over(60, n), 'PRINT 5')
        T('s1_om_stored_%d' % n, '10 ' + over(60, n), 'PRINT 5', 'LIST')
    T('s1_om_keeps_line', '10 PRINT 1', '10 ' + over(60, 251), 'LIST', 'RUN')
    T('s1_om_keeps_vars', 'A=7', '10 ' + over(60, 251), 'PRINT A')
    T('s1_om_empty_strings', 'PRINT ' + '""' * 122, 'PRINT 2')
    T('s1_om_numbers', 'A=' + '+'.join(['1'] * 62), 'PRINT A', 'A=' + '+'.join(['1'] * 63), 'PRINT A')
    T('s2_om_no_cont', '10 STOP', 'RUN', over(60, 251), 'CONT')

    # ---- LIST: the space after the number
    T('s1_list_colon', '10 :', '20 :PRINT 1', '30 ::', '40  : REM x', '50 PRINT:', 'LIST')

    # ---- FOR wants a plain number variable
    T('s2_for_sn_string', 'FOR A$=1 TO 2', 'PRINT 1')
    T('s2_for_sn_string_value', 'FOR A$="a" TO "b"')
    T('s2_for_sn_element', 'FOR A(1)=1 TO 2', 'PRINT 1')
    T('s2_for_sn_element_far', 'FOR A(11)=1 TO 2', 'PRINT 1')

    # ---- what a typed line left open is forgotten by the next, unless CONT is possible
    T('s2_stack_typed_for', 'FOR I=1 TO 3', 'NEXT', 'PRINT I')
    P('s2_stack_typed_gosub', ['100 PRINT 1:STOP'], 'RETURN', run='GOSUB 100')
    P('s2_stack_typed_goto_for', ['10 FOR I=1 TO 3'], 'NEXT I', run='GOTO 10')
    P('s2_stack_after_end', ['10 FOR I=1 TO 3:END'], 'NEXT')
    P('s2_stack_after_error', ['10 FOR I=1 TO 3:PRINT 1/0'], 'NEXT')
    P('s2_stack_kept_for_cont', ['10 FOR I=1 TO 3:PRINT I;:STOP:NEXT'], 'PRINT 5', 'A=1', 'CONT', 'CONT', 'CONT')
    P('s2_stack_kept_next', ['10 FOR I=1 TO 3:STOP'], 'NEXT', 'PRINT I')

    # ---- commas in brackets, and what goes in a function's
    for name, expr in [
        ('plain', '(1,2)'), ('plain_then_fn', '(1,2);ABS(3)'), ('element', 'A(1,2)'),
        ('abs2', 'ABS(1,2)'), ('abs_str_num', 'ABS("a",1)'), ('abs_num_str', 'ABS(1,"a")'),
        ('len2', 'LEN("a","b")'), ('len_str_num', 'LEN("a",1)'), ('rnd2', 'RND(1,2)'),
        ('chr2', 'CHR$(65,66)'), ('str2', 'STR$(1,2)'), ('peek_str', 'PEEK("a")'), ('fre2', 'FRE(1,2)'),
        ('left1', 'LEFT$("abc")'), ('left3', 'LEFT$("abc",1,2)'), ('left_nums', 'LEFT$(1,2)'),
        ('left_strs', 'LEFT$("a","b")'), ('right1', 'RIGHT$("abc")'), ('mid1', 'MID$("abc")'),
        ('mid4', 'MID$("abc",1,2,3)'), ('mid_nums', 'MID$(1,2,3)'), ('mid_str_at', 'MID$("abc","x")'),
        ('mid_str_len', 'MID$("abc",1,"x")'), ('mid_str_at3', 'MID$("abc","x",1)'),
        ('nested', 'LEFT$(MID$("abcdef",ABS(-2),3),SGN(9)+1)'),
    ]:
        T('s3_brackets_' + name, 'PRINT ' + expr)

    # ---- READ and DATA
    P('s4_data_colon_unseen', ['10 PRINT 1:DATA 5', '20 :DATA 6', '30 DATA 7', '40 READ A:PRINT A:READ A'])
    P('s4_data_spaces_first', ['10    DATA 5', '20 READ A:PRINT A'])
    P('s4_data_mixed_lines', ['10 FOR I=1 TO 3:READ N$,A,B$:PRINT N$;A;B$:NEXT', '20 DATA ann,1', '30 DATA x',
                              '40 PRINT "between"', '50 DATA "b, b",-2,"y y",cat', '60 DATA 3', '70 DATA z'])
    P('s4_data_one_a_line', ['10 READ A,A$,B,B$:PRINT A;A$;B;B$', '20 DATA 1', '30 DATA two', '40 DATA 3',
                             '50 DATA " four "'])
    P('s4_data_trailing_comma', ['10 READ A,B,C:PRINT A;B;C', '20 DATA 1,', '30 DATA 9'])
    P('s4_data_between_inputs', ['10 READ A:INPUT B:READ C:INPUT D$:READ E$:PRINT A;B;C;D$;E$',
                                 '20 DATA 1,2,three'], '50', 'typed')
    P('s4_data_od_mixed', ['10 READ A$,A:PRINT A$;A:GOTO 10', '20 DATA p,1,q', '30 DATA 2,r'])
    P('s4_data_sn_second_line', ['10 READ A,B', '20 DATA 1', '30 DATA two'])
    P('s4_data_quoted_colon', ['10 READ A$,B$:PRINT A$;B$', '20 DATA "a:b",c:d'])
    P('s4_restore_mid', ['10 READ A,B:RESTORE:READ C,D,E:PRINT A;B;C;D;E', '20 DATA 1', '30 DATA 2,3'])
    P('s4_restore_first', ['10 RESTORE:READ A$:PRINT A$', '20 DATA once'])
    P('s4_restore_after_od', ['10 READ A:PRINT A:RESTORE:READ A:PRINT A', '20 DATA 4'], 'RESTORE:READ B:PRINT B')
    P('s4_restore_loop', ['10 FOR I=1 TO 3:RESTORE:READ A$,B:PRINT A$;B;:NEXT', '20 DATA k,8,9'])
    P('s4_restore_sn', ['10 RESTORE 1'])

    # ---- ELSE
    for name, lines in [
        ('both_nested', ['10 FOR A=0 TO 1:FOR B=0 TO 1:GOSUB 100:NEXT B,A:END',
                         '100 IF A THEN IF B THEN PRINT 11 ELSE PRINT 10 ELSE IF B THEN PRINT 1 ELSE PRINT 0',
                         '110 RETURN']),
        ('three_deep', ['10 FOR A=0 TO 7:GOSUB 100:NEXT:END',
                        '100 IF A AND 4 THEN IF A AND 2 THEN IF A AND 1 THEN PRINT 7; ELSE PRINT 6; ELSE PRINT 5;',
                        '110 RETURN']),
        ('string_holds_else', ['10 IF 0 THEN PRINT "ELSE" ELSE PRINT "right"']),
        ('number_looks_like', ['10 IF 0 THEN A=40000:B=34 ELSE PRINT "n"', '20 PRINT A;B']),
        ('no_then', ['10 IF 0 PRINT 1 ELSE PRINT 2', '20 IF 1 PRINT 3 ELSE PRINT 4']),
        ('for_in_else', ['10 IF 0 THEN END ELSE FOR I=1 TO 3:PRINT I;:NEXT']),
        ('for_in_then', ['10 IF 1 THEN FOR I=1 TO 3:PRINT I;:NEXT ELSE PRINT "no"', '20 PRINT "end"']),
        ('gosub_in_else', ['10 IF 0 THEN GOSUB 100 ELSE GOSUB 200:PRINT "r"', '20 END', '100 PRINT 1:RETURN',
                           '200 PRINT 2:RETURN']),
    ]:
        P('s4_else_' + name, lines)
    T('s4_else_typed', 'IF 0 THEN PRINT 1 ELSE PRINT 2', 'IF 1 THEN PRINT 3 ELSE PRINT 4')

    # ---- ON
    for v in (-255, 255, 256, 257, -32768):
        P('s4_on_range_%s' % str(v).replace('-', 'm'),
          ['10 A=%d:ON A GOSUB 100:PRINT "next"' % v, '20 END', '100 PRINT 1:RETURN'])
    P('s4_on_gosub_loop', ['10 FOR I=0 TO 4:ON I GOSUB 100,200,300:PRINT ".";:NEXT:END',
                           '100 PRINT "a";:RETURN', '200 PRINT "b";:RETURN', '300 PRINT "c";:RETURN'])
    P('s4_on_gosub_nested', ['10 ON 2 GOSUB 100,200:PRINT "back":END', '100 PRINT "a":RETURN',
                             '200 ON 1 GOSUB 100:PRINT "b":RETURN'])
    P('s4_on_after_if', ['10 IF 1 THEN ON 2 GOTO 20,30', '20 PRINT 2', '30 PRINT 3'])
    P('s4_on_else', ['10 IF 1 THEN ON 9 GOTO 20 ELSE PRINT "no"', '20 PRINT 2'])
    P('s4_on_sn_junk_gosub', ['10 ON 1 GOSUB 20,x', '15 END', '20 PRINT 2:RETURN'])
    P('s4_on_sn_comma_gosub', ['10 ON 1 GOSUB 20,', '15 END', '20 PRINT 2:RETURN'])

    # ---- TAB, SPC, LOCATE
    for name, text in [
        ('tab_each', 'FOR I=0 TO 6:PRINT TAB(I);"*":NEXT'), ('tab_twice', 'PRINT TAB(5);"a";TAB(5);"b";TAB(9);"c"'),
        ('tab_low_bits', 'PRINT TAB(-251);"x";TAB(512);"y"'), ('spc_low_bits', 'PRINT "a";SPC(768);"b";SPC(-255);"c"'),
        ('tab_expr', 'N=4:PRINT TAB(N*3+1);N;SPC(N-1);N'), ('tab_str', 'PRINT TAB(LEN("abcd"));"x"'),
        ('spc_then_comma', 'PRINT SPC(14),"x";SPC(13),"y"'), ('spc_sn', 'A=SPC(1)'),
        ('tab_no_close', 'PRINT TAB(3'), ('tab_string', 'PRINT TAB("a")'),
    ]:
        T('s4_tab_' + name, text)
    T('s4_screen_locate_vars', 'R=3:C=7:LOCATE R+1,C*2:PRINT "*"')
    T('s4_screen_locate_loop', 'FOR I=1 TO 3:LOCATE I,I*3:PRINT I;:NEXT')
    T('s4_screen_locate_odd', 'LOCATE 0,0:PRINT 1', 'LOCATE -1,300:PRINT TAB(50);2')
    T('s4_screen_locate_sn', 'LOCATE 5')

    # ---- memory high up, and waiting
    T('s4_mem_high', 'POKE 50001,1:POKE 55000,2:POKE 60000,3:PRINT PEEK(50001);PEEK(55000);PEEK(60000)')
    T('s4_mem_high_signed', 'POKE 60000,200:PRINT PEEK(-5536)', 'POKE -5535,77:PRINT PEEK(60001)')
    T('s4_mem_high_expr', 'A=25000:POKE A*2+1,A:PRINT PEEK(A+A+1)')
    # arrays so big that they come down below $8000: what is stored there must stay, of every kind, and no FOR counts in an element
    P('s4_arrays_low', ['10 DIM Z(7600),F(300),G%(300),S$(9)', '20 FOR I=0 TO 300:F(I)=I+.5:G%(I)=I:NEXT:FOR I=0 TO 9:S$(I)=STR$(I)+"x":NEXT',
                        '30 FOR I=0 TO 300:IF F(I)<>I+.5 OR G%(I)<>I THEN C=C+1', '40 NEXT:PRINT C;S$(0);S$(9);F(0);F(300)'])
    P('s4_array_all_ram', ['10 S=8190:DIM F(S):FOR I=0 TO S:F(I)=I:NEXT', '20 FOR I=0 TO S:IF F(I)<>I THEN C=C+1', '30 NEXT:PRINT C'])
    P('s4_for_low_element', ['10 DIM Z(8000),A(3)', '20 FOR A(1)=1 TO 3:NEXT'])
    P('s4_mem_high_keeps', ['10 POKE 52000,123', '20 A$="x"+"y":DIM A(100):PRINT PEEK(52000)'])
    T('s4_mem_pause_one', 'PAUSE 1:PRINT 1')
    P('s4_mem_pause_loop', ['10 FOR I=1 TO 5:PAUSE 1:PRINT I;:NEXT'])

    # ---- RANDOMIZE 0 starts from 1
    T('s4_rnd_zero', 'RANDOMIZE 0:PRINT RND(1000);RND(1000)', 'RANDOMIZE 1:PRINT RND(1000);RND(1000)')


for _f in (step1, step2, step3, step4, step56, settled):
    _f()


# =========================================================================== random
def number(r):
    return str(r.choice([r.randint(0, 9), r.randint(0, 100), r.randint(0, 32767),
                         r.choice([0, 1, 2, 255, 256, 32767, 32768, 65535])]))


def expression(r, have, depth=3, names=()):
    if depth <= 0 or r.random() < 0.25:
        if names and r.random() < 0.6:
            return r.choice(names)
        return ('-' if r.random() < 0.2 else '') + number(r)

    def sub():
        return expression(r, have, depth - 1, names)

    ops = ['+', '-', '*', '/', '=', '<>', '<', '>', '<=', '>=']
    ops += [o for o in ('MOD', 'AND', 'OR', 'XOR') if o in have]
    unary = ['-', '(']
    unary += [u for u in ('NOT', 'ABS', 'SGN') if u in have]
    if r.random() < 0.25:
        u = r.choice(unary)
        if u == '-':
            return '-' + sub()
        if u == '(':
            return '(' + sub() + ')'
        if u == 'NOT':
            return 'NOT ' + sub()
        return '%s(%s)' % (u, sub())
    op = r.choice(ops)
    left, right = sub(), sub()
    if op in ('/', 'MOD') and r.random() < 0.97:        # now and then a /0 is welcome
        right = r.choice(['-1', '2', '3', '7', '10', '-13', '100', '32767', str(r.randint(1, 500))])
    if op in ('MOD', 'AND', 'OR', 'XOR'):
        op = ' %s ' % op
    text = left + op + right
    return '(' + text + ')' if r.random() < 0.3 else text


def random_expressions(r, have):
    lines = []
    for _ in range(6):
        e = expression(r, have, r.randint(2, 4))
        while len(e) > 200:
            e = expression(r, have, 3)
        lines.append('PRINT ' + e)
    return keys_of(lines)


NAMES = ['A', 'B', 'C', 'D']


def simple(r, have, loop_names):
    """One statement that goes nowhere."""
    seen = NAMES + list(loop_names)
    what = r.random()
    if what < 0.5:
        return '%s%s=%s' % ('LET ' if r.random() < 0.2 else '', r.choice(NAMES),
                            expression(r, have, 2, seen))
    items = [r.choice([expression(r, have, 1, seen), '"%s"' % r.choice(['x', 'y=', ' ', ''])])
             for _ in range(r.randint(1, 3))]
    text = 'PRINT ' + items[0]
    for item in items[1:]:
        text += r.choice([';', ',']) + item
    return text + r.choice(['', '', ';', ','])


def random_program(r, have):
    """Blocks of lines. Jumps only go forward, to the start of a later block."""
    blocks, subs = [], []
    if 'GOSUB' in have and 'RETURN' in have:
        subs = [1000, 1100]

    def body(loop_names):
        x = r.random()
        if x < 0.2:
            cond = expression(r, have, 2, NAMES + list(loop_names))
            text = 'IF %s THEN %s' % (cond, simple(r, have, loop_names))
            if r.random() < 0.3:
                text += ':' + simple(r, have, loop_names)
            if 'ELSE' in have and r.random() < 0.4:
                text += ' ELSE ' + simple(r, have, loop_names)
            return text
        if x < 0.3 and subs:
            return 'GOSUB %d' % r.choice(subs)
        text = simple(r, have, loop_names)
        if r.random() < 0.3:
            text += ':' + simple(r, have, loop_names)
        return text

    def loop(loop_names):
        var = 'IJ'[len(loop_names)]
        step = r.choice([1, 1, 2, -1, -3])
        first = r.randint(-5, 5)
        head = 'FOR %s=%d TO %d' % (var, first, first + step * r.randint(0, 3))
        if step != 1:
            head += ' STEP %d' % step
        lines = [head]
        for _ in range(r.randint(1, 3)):
            if not loop_names and r.random() < 0.25:
                lines += loop([var])
            else:
                lines.append(body(loop_names + [var]))
        lines.append(r.choice(['NEXT', 'NEXT ' + var]))
        return lines

    for _ in range(r.randint(3, 8)):
        x = r.random()
        if x < 0.25 and 'FOR' in have and 'NEXT' in have:
            lines = loop([])
            blocks.append([':'.join(lines)] if r.random() < 0.2 and not any('IF ' in l for l in lines) else lines)
        elif x < 0.4:
            jump = r.choice(['IF %s THEN {}' % expression(r, have, 2, NAMES),
                             'IF %s GOTO {}' % expression(r, have, 2, NAMES)])
            blocks.append([jump])
        elif x < 0.45:
            blocks.append(['GOTO {}'])
        else:
            blocks.append([body([])])
    blocks.append(['PRINT A;B;C;D'])
    starts, n = [], 10
    for b in blocks:
        starts.append(n)
        n += 10 * len(b)
    program, n = [], 10
    for i, b in enumerate(blocks):
        for line in b:
            if '{}' in line:
                line = line.format(r.choice(starts[i + 1:]))
            program.append('%d %s' % (n, line))
            n += 10
    if subs:
        program.append('%d END' % n)
        for at in subs:
            program.append('%d %s' % (at, simple(r, have, [])))
            program.append('%d RETURN' % (at + 10))
    init = ['%d %s=%s' % (i + 1, v, number(r)) for i, v in enumerate(NAMES)]
    extra = ['LIST'] if r.random() < 0.3 else []
    return keys_of(init + program + ['RUN'] + extra)


def random_tests(count, seed, have):
    out = []
    for i in range(count):
        for kind, make in (('expr', random_expressions), ('prog', random_program)):
            r = random.Random('%d %s %d' % (seed, kind, i))
            out.append(('rnd_%s_%d_%03d' % (kind, seed, i), make(r, have), ()))
    return out


# =========================================================================== programs
# The programs in banks/languages/basic/programs/, pasted in as they are (CR LF and all), then RUN and this input.
# (bytes are typed as they are: a key for INKEY$ has no Enter after it)
PROGRAMS = [
    ('SIEVE', []),
    # seed 1234: the numbers are 539, then 637
    ('GUESS', ['1234', 'abc', '500', '750', '625', '562', '531', '546', '538', '542', '540', '539', 'y',
               '1001', '500', '750', '625', '687', '656', '640', '632', '636', '638', '637', 'N']),
    ('MANDEL', []),
    ('MAZE', ['77']),
    ('CARAVAN', ['Ada', '42', b'x',
                 'B', '1', '20', 'T', '2', 'S', '1', '20', 'b', '2', '20', 'T', '1', 's', '2', '20',
                 'B', '1', '99', 'B', '7', 'x', 'T', '1', 'T', '3', 'B', '3', '5', 'T', '4', 'S', '3', '5',
                 'S', '3', '1', 'B', '4', '3', 'W', 'T', '3', 'S', '4', '3', 'W', 'W', 'W', 'W', 'W', 'W',
                 'W', 'W', 'W', 'W', 'W', 'W', 'W', 'W']),
]
PROGRAM_STEPS = 20_000_000_000


def program_keys(name, answers):
    with open(os.path.join(places.programs('basic'), name + '.BAS'), 'rb') as f:
        return f.read() + keys_of(['RUN'] + list(answers))


def run_programs(harness, only, verbose):
    passed = failed = 0
    for name, answers in PROGRAMS:
        if not name.startswith(only.upper()):
            continue
        keys = program_keys(name, answers)
        expected = ref_basic.run(keys)
        got = harness.run(keys, maxsteps=PROGRAM_STEPS)
        ran = '%s steps, ended: %s' % (harness.last.get('steps'), harness.last.get('ended'))
        if got == expected:
            passed += 1
            print('pass %s.BAS (%s)' % (name, ran))
            if verbose:
                print(got[got.index(b'\r\nRUN\r\n'):].decode('latin-1'))
        else:
            failed += 1
            at = next((i for i, (a, b) in enumerate(zip(expected, got)) if a != b), min(len(expected), len(got)))
            print('FAIL %s.BAS (%s)' % (name, ran))
            show('expected', expected, at)
            show('got', got, at)
    print('%d passed, %d failed' % (passed, failed))
    sys.exit(1 if failed else 0)


# =========================================================================== running
def read_have():
    with open(os.path.join(HERE, 'basic_have.txt')) as f:
        return {w for w in (line.strip().upper() for line in f) if w}


def needs(keys, timed):
    """What the ROM must have for this test."""
    s = ref_basic.Session(keys, timed)
    s.session()
    want = s.used - set(ref_basic.RELATIONS)
    letter = ref_basic.is_letter

    def at(toks, i):
        return toks[i] if 0 <= i < len(toks) else ('', '')

    for toks in s.lines_seen:
        for i, t in enumerate(toks):
            nxt = at(toks, i + 1)
            if letter(t):
                # (whether two letters side by side are one name, the reference's run tells)
                if 'NAME2' in want and (letter(nxt) or (nxt[0] == 'n' and nxt[1] < 10)):
                    nxt = at(toks, i + 2)
                if nxt == ('c', '$'):
                    want.add('LEN')
                    nxt = at(toks, i + 2)
                if nxt == ('c', '('):
                    want.add('DIM')
            elif t[0] == 's':
                beside = {at(toks, i - 1)[1], nxt[1]}
                if beside & {'+', '=', '<', '>', '<=', '>=', '<>'}:
                    want.add('LEN')
            elif t == ('k', 'LIST') and (nxt[0] == 'n' or nxt == ('c', '-')):
                want.add('GOSUB')
    return want


def show(label, data, at):
    start = max(0, at - 60)
    print('  %-8s %d bytes, from %d: %r' % (label, len(data), start, data[start:at + 200]))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--ref', action='store_true')
    ap.add_argument('--only', default='')
    ap.add_argument('--random', type=int, default=25)
    ap.add_argument('--seed', type=int, default=1)
    ap.add_argument('-v', action='store_true')
    ap.add_argument('--programs', action='store_true')
    args = ap.parse_args()

    have = read_have()
    harness = None
    if not args.ref:
        import harness_basic as harness
        rom = places.rom('basic.bin')
        if not os.path.exists(rom):
            sys.exit('there is no basic.bin to test; use --ref')

    if args.programs:
        import harness_basic
        run_programs(harness_basic, args.only, args.v)

    tests = TESTS + random_tests(args.random, args.seed, have)
    names = [t[0] for t in tests]
    assert len(names) == len(set(names)), 'two tests have one name'
    passed = failed = skipped = 0
    for name, keys, timed in tests:
        if not name.startswith(args.only):
            continue
        try:
            missing = needs(keys, timed) - have
            # --ref checks the reference itself, so it runs everything with everything
            if missing and not args.ref:
                skipped += 1
                if args.v:
                    print('skip %s: needs %s' % (name, ' '.join(sorted(missing))))
                continue
            expected = ref_basic.run(keys, timed, None if args.ref else have)
        except Exception:
            failed += 1
            print('FAIL %s: the reference crashed or did not end\n  keys %r' % (name, keys))
            traceback.print_exc(limit=-3)
            continue
        if args.ref:
            passed += 1
            if args.v:
                print('%s\n  keys %r\n  out  %r' % (name, keys, expected))
            continue
        try:
            got = harness.run(keys, timed)
        except Exception as e:
            failed += 1
            print('FAIL %s: the machine side: %r\n  keys %r' % (name, e, keys))
            continue
        if got == expected:
            passed += 1
            if args.v:
                print('pass', name)
            continue
        failed += 1
        at = next((i for i, (a, b) in enumerate(zip(expected, got)) if a != b), min(len(expected), len(got)))
        print('FAIL %s' % name)
        print('  keys     %r' % keys)
        if timed:
            print('  timed    %r' % (timed,))
        show('expected', expected, at)
        show('got', got, at)
        print('  the run ended: %s after %s steps' % (harness.last.get('ended'), harness.last.get('steps')))
    print('%d passed, %d failed, %d skipped' % (passed, failed, skipped))
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    main()
