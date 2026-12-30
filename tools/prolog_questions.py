"""The questions that tools/test_prolog.py asks our Prolog and GNU Prolog. One in each line. After ==> comes what ours says where that is not what GNU Prolog says,
and after %% why. A line that begins with READ is only a term: it is read, and written back twice, with writeq and with write_canonical."""
GROUPS = {}


def group(name, text, program=''):
    GROUPS[name] = program, [line.strip() for line in text.strip().split('\n') if line.strip()]


group('control', r"""
true
fail
X = 1
X = 1, Y = 2
X = 1 ; X = 2
(X = 1 ; X = 2), Y = X
p(X)
p(X), X > 1
p(X), !
(p(X), ! ; X = 9)
p(X), p(Y), X < Y
q(X)
r(X)
s(X)
t(X, Y)
once(p(X))
\+ p(7)
\+ p(1)
\+ fail
\+ \+ X = 1
(p(X) -> true ; X = none)
(p(9) -> X = yes ; X = no)
(fail -> X = 1)
(true -> X = 1)
(p(X) -> p(Y))
(fail -> X = 1 ; fail -> X = 2 ; X = 3)
(X = 1, fail ; X = 2)
(true ; X = 2)
(p(X), X > 1 -> Y = X ; Y = 0)
G = p(X), G
G = p(X), call(G)
G = (p(X), !), call(G), Y = 1
call((p(X), !))
call((p(X), ! ; X = 9))
(call(!), X = 1 ; X = 2)
(X = 1 ; X = 2), call(!)
call((fail ; true))
call((fail, 1)) ==>  %% a goal is looked at when its turn comes
call((true ; 1)) ==> []\ntype_error(callable,1) %% a goal is looked at when its turn comes
call(p, X)
call(plus3(1), 2, Y)
G = plus3(1, 2), call(G, X)
call(X)
call(1)
call((foo:-bar))
X = 1, call((X = 1, true))
forall(p(X), X > 0)
forall(p(X), X > 1)
forall(fail, true)
\+ (p(X), X > 5)
between(1, 4, X)
between(1, 1, X)
between(3, 1, X)
between(1, 5, 3)
between(1, 5, 7)
between(X, 5, 7)
between(1, 3, X), X >= 2
repeat, !
findall(X, (repeat, !, X = 1), L)
loop(300)
count(0, 200, X)
undefined_one
undefined_one(1, 2)
catch(undefined_one, error(existence_error(A, B), _), true)
X = f(Y), Y = 1
X = Y, Y = Z, Z = 3
u(X)
v(X)
w(1, X)
w(2, X)
w(3, X)
""", '''
p(1). p(2). p(3).
q(X) :- p(X), X > 1, !.
q(9).
r(X) :- p(X).
r(X) :- X = 4.
s(X) :- ( p(X), X > 1 -> true ; X = 0 ).
t(X, Y) :- p(X), \\+ X = 2, p(Y), Y > X.
plus3(X, Y, Z) :- Z is X + Y.
loop(0) :- !.
loop(N) :- M is N - 1, loop(M).
count(N, N, N) :- !.
count(I, N, X) :- J is I + 1, count(J, N, X).
u(X) :- ( X = 1 ; X = 2 ), ( X = 1 -> fail ; true ).
u(3).
v(X) :- \\+ \\+ X = 1, var(X), X = bound.
w(1, one) :- !.
w(2, X) :- !, X = two.
w(_, many).
''')

group('terms', r"""
X = f(a, B, c), f(A, b, C) = X
f(X, X) = f(1, 2)
f(X, X) = f(1, Y)
f(X, Y) = f(Y, X), X = 1
[H|T] = [1, 2, 3]
[H|T] = []
[A, B|C] = [1, 2]
[X, Y] = [Y, 1]
a = 'a'
'a b' = X
"abc" = X
f(X) \= f(1)
f(1) \= f(2)
X \= Y
functor(foo(a, b), N, A)
functor(foo, N, A)
functor(7, N, A)
functor([a], N, A)
functor(X, foo, 3)
functor(X, foo, 0)
functor(X, 7, 0)
functor(X, 7, 1)
functor(X, foo, -1) ==> type_error(integer,-1) %% the ISO standard has another error here; ours says what is wrong all the same
functor(X, Y, 1)
functor(X, foo, a)
functor(X, foo(a), 1) ==> type_error(atom,foo(a)) %% the ISO standard has another error here; ours says what is wrong all the same
functor(X, '.', 2)
functor("ab", N, A)
arg(1, f(a, b), X)
arg(N, f(a, b), X) ==> [1,a]\n[2,b] %% every argument, one after the other, as in most systems
arg(3, f(a, b), X)
arg(0, f(a, b), X)
arg(1, a, X)
arg(1, X, Y)
arg(a, f(a), X) ==>  %% false, where GNU raises an error
arg(N, [a, b], X) ==> [1,a]\n[2,[b]] %% every argument, one after the other, as in most systems
f(a, b) =.. L
f =.. L
7 =.. L
[a] =.. L
X =.. [f, 1, Y]
X =.. [7]
X =.. [f]
X =.. [7, 1]
X =.. Y
X =.. [Y, 1]
X =.. [] ==> type_error(list,[]) %% the ISO standard has another error here; ours says what is wrong all the same
X =.. [f|Y]
X =.. ['.', 1, []]
copy_term(f(X, Y, X), Z)
copy_term(X, Z)
copy_term(a, Z)
X = 1, copy_term(f(X, Y), Z)
copy_term([X, Y, X|Z], W)
var(X)
X = 1, var(X)
nonvar(X)
nonvar(a)
atom(a)
atom([])
atom("a")
atom(1)
atom(f(a))
atom(X)
number(1)
number(a)
integer(-3)
atomic(a)
atomic(1)
atomic(f(a))
atomic(X)
compound(f(a))
compound([a])
compound([])
compound(a)
compound(X)
callable(a)
callable(f(a))
callable(1)
callable(X)
is_list([a, b])
is_list([a|X])
is_list(a)
is_list([])
ground(f(a, [b]))
ground(f(a, [b|X]))
a == a
a == b
X == X
X == Y
X = Y, X == Y
f(X) == f(X)
f(X) == f(Y)
X \== Y
a \== a
1 @< a
a @< b
b @< a
f(a) @< g(a)
g(a) @< f(a, b)
f(a, b) @< g(a)
X @< 1
f(b) @> f(a)
a @=< a
a @>= b
[] @< a
[1] @< [2]
[1] @< f(1)
compare(X, 1, 2)
compare(X, a, a)
compare(X, b, a)
compare(X, f(a), a)
compare(X, -1, -2)
compare(X, 100000, 99999)
compare(X, -100000, 5)
sort([c, a, b, a], L)
sort([], L)
sort([3, f(x), a, 1, "z", X, b, -5], L)
sort(a, L)
sort([a|X], L) ==> type_error(list,[a|_]) %% the ISO standard has another error here; ours says what is wrong all the same
msort([c, a, b, a], L)
keysort([b - 1, a - 2, b - 0, a - 1], L) ==> existence_error(procedure,keysort/2) %% left out: no room
keysort([1 - a, 1 - b, 0 - c], L) ==> existence_error(procedure,keysort/2) %% left out: no room
keysort([a], L) ==> existence_error(procedure,keysort/2) %% left out: no room
setof(X, member(X, [c, a, b, a]), L)
setof(X - Y, member(X - Y, [2 - a, 1 - b, 2 - a]), L)
setof(X, member(X - Y, [2 - a, 1 - b, 3 - a]), L)
setof(X, Y ^ member(X - Y, [2 - a, 1 - b, 3 - a]), L)
setof(X, fail, L)
bagof(X, member(X, [c, a, b, a]), L)
bagof(X, member(X - Y, [2 - a, 1 - b, 3 - a]), L)
bagof(X, Y ^ member(X - Y, [2 - a, 1 - b, 3 - a]), L)
bagof(X, fail, L)
setof(K - L, setof(X, member(K - X, [b - 2, a - 1, b - 1]), L), M)
setof(X, Y ^ Z ^ member(f(X, Y, Z), [f(2, a, b), f(1, c, d), f(2, e, f)]), L)
bagof(X, member(X, [A, b, B]), L), A = 1, B = 2
Y = a, bagof(X, member(X - Y, [2 - a, 1 - b, 3 - a]), L)
bagof(f(X, Z), member(X - Y - Z, [2 - a - c, 1 - b - d, 3 - a - c]), L)
bagof(X, member(X - g(Y, Z), [1 - g(a, b), 2 - g(b, a), 3 - g(a, b)]), L)
findall(X, member(X, [c, a, b]), L)
findall(X - Y, member(X, [a, b]), L)
findall(X, fail, L)
findall(f(X, Z), member(X, [1, 2]), L)
findall(X, (member(X, [1, 2, 3]), X > 1), [A|B])
findall(X, member(X, [1, 2]), [3])
findall(L, findall(X, member(X, [1, 2]), L), M)
findall(X, Y, L)
""")

group('atoms', r"""
atom_codes(abc, X)
atom_codes(X, "abc")
atom_codes(X, [0'a, 0'b])
atom_codes(123, X) ==> [[49,50,51]] %% a number has letters too: many programs want that
atom_codes(X, "123"), atom(X)
atom_codes([], X)
atom_codes(X, Y)
atom_codes(f(a), X)
atom_codes(X, [0'a|Y])
atom_codes(X, "")
atom_codes('', X)
atom_chars(abc, X)
atom_chars(X, [a, b, c])
atom_chars(X, ['1', '2']), atom(X)
atom_chars(123, X) ==> [['1','2','3']] %% a number has letters too: many programs want that
atom_chars(abc, [X|Y])
atom_length(abc, X)
atom_length('', X)
atom_length(123, X) ==> [3] %% a number has letters too: many programs want that
atom_length(X, Y)
atom_length(f(a), X)
atom_length(abc, foo) ==>  %% false, where GNU raises an error
char_code(a, X)
char_code(X, 0'b)
char_code(X, Y)
number_codes(X, "123")
number_codes(123, X)
number_codes(X, " 12")
number_codes(X, "-12")
number_codes(X, "0x1F")
number_codes(X, "0'a") ==>  %% only digits and a sign
number_codes(X, "foo") ==>  %% false, where GNU raises an error
number_codes(X, "1x") ==>  %% false, where GNU raises an error
number_codes(X, Y)
number_chars(X, ['1', '2']) ==> existence_error(procedure,number_chars/2) %% left out: no room
number_chars(12, X) ==> existence_error(procedure,number_chars/2) %% left out: no room
number_chars(X, [a]) ==> existence_error(procedure,number_chars/2) %% left out: no room
atom_concat(abc, def, X)
atom_concat(abc, X, abcdef)
atom_concat(X, def, abcdef)
atom_concat(X, Y, abc)
atom_concat(abc, X, abd)
atom_concat(X, abc, Y)
atom_concat(a, 1, X) ==> [a1] %% a number has letters too: many programs want that
atom_concat(ab, cd, abcd)
format("a ~w b ~a~n", [f(1), c])
format('no more~n', []), format("~w~w", ['A b', [x, 'Y']])
format("~w and ~w", ["ab", 1 + 2])
sub_atom(abcde, 1, 3, A, X)
sub_atom(abc, B, 2, A, X)
sub_atom(abc, B, L, 0, X)
sub_atom(abracadabra, B, 3, _, abr)
sub_atom(abc, B, L, A, bc)
sub_atom(ab, B, L, A, X)
sub_atom(X, 1, 1, A, Y)
upcase_atom(X, abc) ==> error %% not in GNU Prolog either
""")
GROUPS['atoms'][1].pop()

group('sums', r"""
X is 1 + 2
X is 7 - 10
X is 6 * 7
X is -6 * 7
X is 7 // 2
X is -7 // 2
X is 7 // -2
X is -7 // -2
X is 7 mod 2
X is -7 mod 2
X is 7 mod -2
X is -7 mod -2
X is 7 rem 2
X is -7 rem 2
X is 7 rem -2
X is - 5
X is -(5)
X is -(-(5))
X is + 5
X is abs(-5)
X is abs(5)
X is sign(-5)
X is sign(0)
X is sign(9)
X is min(3, 4)
X is max(3, 4)
X is min(-3, -4)
X is max(-3, -4)
X is 5 /\ 3
X is 5 \/ 3
X is xor(5, 3)
X is \ 5
X is 1 << 10
X is 1024 >> 3
X is -1024 >> 3
X is 1 << 20
X is 2 ** 10 ==> [1024] %% whole numbers only
X is 2 ^ 10
X is 3 ^ 5
X is 2 ^ 0
X is 0 ^ 0
X is (-2) ^ 3
X is 100000 * 100
X is 99999 + 1
X is 123456 // 1000
X is 123456 mod 1000
X is 1000000 - 999999
X is -100000
X is 0x1F
X is 0'a
X is 0'a + 1
X is 0b101 ==> SYNTAX %% no binary and octal numbers: 0x is enough
X is 0o17 ==> SYNTAX %% no binary and octal numbers: 0x is enough
X is 8191 + 1
X is 8192 - 1
X is -8192
X is -8192 - 1
X is -8193 + 1
X is 65535 * 2
X is 65536 * 32767
X is 2147483647
X is 2147483647 + 0
X is -2147483647 - 1
X is 1 + 2 * 3 - 4 // 2
X is (1 + 2) * 3
X is 1 / 0
X is 1 // 0
X is 1 mod 0
X is 1 rem 0
X is a
X is foo(1)
X is foo + 1
X is Y
X is 1 + Y
X is "a"
X is [5]
X = 5, Y is X * X
3 is 1 + 2
4 is 1 + 2
1 + 2 =:= 3
1 + 2 =\= 3
1 < 2
2 < 1
2 =< 2
2 >= 3
3 > 2
-1 < 1
100000 > 99999
-100000 < 100000
-100000 < -99999
X < 1
a < 1
1 =:= 1
100000 =:= 50000 * 2
X = 1 + 2, Y is X + X
succ(3, X) ==> existence_error(procedure,succ/2) %% left out: no room
succ(X, 4) ==> existence_error(procedure,succ/2) %% left out: no room
succ(X, 0) ==> existence_error(procedure,succ/2) %% left out: no room
""")

group('database', r"""
assertz(f1(1)), assertz(f1(2)), f1(X)
asserta(f1(0)), f1(X)
retract(f1(1)), f1(X)
retract(f1(X))
f1(X)
assertz(foo:-1)
assertz((foo:-X)), clause(foo, B)
assertz(X)
assertz((X:-true))
assertz(3)
assertz((atom(_):-true))
asserta(atom(_))
assertz((g1(X):-X > 1, write(X))), clause(g1(A), B)
clause(p(X), B)
clause(X, B)
clause(4, B)
clause(atom(_), B) ==>  %% false, where GNU raises an error
clause(none_such, B)
p(X), assertz(p(9)), fail ; p(X)
retract((p(X):-true)), X > 2, !, findall(Y, p(Y), L)
retract((r1(X):-B))
retract(none_such(1))
retract(X)
retract(atom(_)) ==>  %% false, where GNU raises an error
r1(X)
assertz(cnt(0)), retract(cnt(X)), Y is X + 1, assertz(cnt(Y)), cnt(Z)
p(X), retract(p(X)), fail ; findall(X, p(X), L)
assertz(big(f(g(h, [1, 2, 3], "ab"), 'A b', 123456, -5))), big(X)
assertz(vv(X, Y, X, f(Z, X))), vv(1, B, C, D)
assertz((k(X) :- ( X = 1 -> true ; X = 2 ), \+ X = 3)), k(X)
assertz((k2 :- !, fail)), assertz(k2), k2
retractall(p(_)), p(X)
retractall(newone(_)), newone(X) ==>  %% ISO: from then on it is a predicate, with no clauses
abolish(foo/a) ==> existence_error(procedure,abolish/1) %% left out: no room
abolish(q1/1), q1(X) ==> existence_error(procedure,abolish/1) %% left out: no room
""", '''
:- dynamic(p/1).
:- dynamic(r1/1).
:- dynamic(q1/1).
:- dynamic(foo/0).
p(1). p(2). p(3).
r1(X) :- X = 1, true.
r1(5).
q1(1).
''')

group('errors', r"""
catch(throw(a), X, true)
catch(throw(f(Y)), X, true)
catch(throw(a), b, true)
catch(catch(throw(a), b, true), X, Y = outer)
catch((X = 1, throw(X)), Y, true)
catch(p(X), _, true)
catch((p(X), X > 1, throw(found(X))), found(Y), true)
catch(fail, X, true)
catch(true, X, Y = 1)
catch(throw(X), error(Y, _), true)
catch(X is foo + 1, error(E, _), true)
catch(atom_length(X, Y), error(E, _), true)
catch(catch(X is 1 / 0, error(type_error(_, _), _), X = 1), error(E, _), X = 2)
throw(my)
throw(_)
catch(number_codes(X, "1a"), error(syntax_error(_), _), true) ==>  %% false, where GNU raises an error
catch(throw(a), a, throw(b))
catch((catch(p(X), _, true), X > 1, throw(late)), late, Y = caught)
""", 'p(1). p(2). p(3).')

group('grammar', r"""
phrase(ab, "ab")
phrase(ab, "abc", R)
phrase(ab, X)
phrase(digits(D), "123", R)
phrase(expr(V), "1+2*3")
phrase(expr(V), "2*3+4*5")
phrase(greeting(N), [hello, W])
phrase(greeting(N), X)
phrase(anything(X), [a, b], R)
phrase([a, b], [a, b, c], R)
phrase([], [a], R)
phrase("ab", X, [c])
phrase(cut(X), [a])
phrase(notb, [a], R)
phrase(notb, [b], R)
phrase(opt(X), [b], R)
phrase(ite(X), [a], R)
phrase(ite(X), [b], R)
phrase(push, [a], R) ==> existence_error(procedure,push/2) %% left out: no room
phrase(callit, [a], R)
phrase((ab, "c"), "abcd", R)
phrase(X, [a])
phrase(nosuch, [a])
expand_term((a --> b, c), X) ==> existence_error(procedure,expand_term/2) %% left out: no room
expand_term((a --> [x], b), X) ==> existence_error(procedure,expand_term/2) %% left out: no room
expand_term((a --> {b}, c), X) ==> existence_error(procedure,expand_term/2) %% left out: no room
expand_term((a --> !, c), X) ==> existence_error(procedure,expand_term/2) %% left out: no room
expand_term((a --> b), X) ==> existence_error(procedure,expand_term/2) %% left out: no room
expand_term((a, [p] --> b), X) ==> existence_error(procedure,expand_term/2) %% left out: no room
expand_term(foo, X) ==> existence_error(procedure,expand_term/2) %% left out: no room
""", r'''
ab --> "a", "b".
digits([D|T]) --> digit(D), digits(T).
digits([D]) --> digit(D).
digit(D) --> [D], { D >= 0'0, D =< 0'9 }.
expr(V) --> term(A), rest(A, V).
rest(A, V) --> "+", !, term(B), { C is A + B }, rest(C, V).
rest(V, V) --> [].
term(V) --> num(A), trest(A, V).
trest(A, V) --> "*", !, num(B), { C is A * B }, trest(C, V).
trest(V, V) --> [].
num(V) --> digit(D), { V is D - 0'0 }.
greeting(N) --> [hello], name(N).
name(world) --> [world].
name(you) --> [you].
anything([]) --> [].
anything([H|T]) --> [H], anything(T).
cut(X) --> [X], !.
cut(none) --> [].
notb --> \+ [b], [_].
opt(yes) --> [a].
opt(no) --> [].
ite(X) --> ( [a] -> { X = 1 } ; { X = 2 } ).
push, [z] --> [a].
callit --> call(one).
one([_|T], T).
''')

group('lists', r"""
append([1, 2], [3], X)
append(X, Y, [1, 2])
append(X, [3], [1, 2, 3])
append([1|X], Y, [1, 2])
member(X, [a, b, c])
member(b, [a, b, c, b])
member(X, []), true
member(f(X), [f(1), g(2), f(3)])
memberchk(X, [a, b])
memberchk(b, [a, b])
length([a, b], X)
length(X, 2)
length([a|X], 3)
length(X, Y), Y >= 2, !
length([], 0)
length(a, X)
length(X, -1) ==>  %% false, where GNU raises an error
length(X, a) ==> type_error(evaluable,a/0) %% the ISO standard has another error here; ours says what is wrong all the same
reverse([1, 2, 3], X)
reverse([], X)
nth0(1, [a, b, c], X)
nth1(1, [a, b, c], X)
nth1(N, [a, b, c], X)
nth0(N, [a, b], b)
last([a, b, c], X)
last([], X)
select(X, [a, b, c], Y)
select(b, [a, b, c], Y)
select(z, [a, b], X)
delete([a, b, a, c], a, X)
exclude1(X)
permutation([1, 2, 3], X)
sum_list([1, 2, 3], X)
max_list([1, 5, 3], X)
max_list([-7], X)
min_list([4, 2, 9, 2], X)
last([a, b, c], X)
min_list([4, 2, 3], X)
maplist(atom, [a, b])
maplist(atom, [a, 1])
maplist(add1, [1, 2, 3], X)
maplist(add1, X, [2, 3])
prefix(X, [a, b]) ==> existence_error(procedure,prefix/2) %% left out: no room
sublist(X, [a, b]) ==> existence_error(procedure,sublist/2) %% left out: no room
nrev([1, 2, 3, 4, 5, 6, 7, 8, 9, 10], X)
qsort([3, 1, 4, 1, 5, 9, 2, 6], X)
queens(6, X), !
hanoi(3, L)
""", '''
exclude1(x).
add1(X, Y) :- nonvar(X), !, Y is X + 1.
add1(X, Y) :- X is Y - 1.
app([], L, L).
app([H|T], L, [H|R]) :- app(T, L, R).
nrev([], []).
nrev([H|T], R) :- nrev(T, S), app(S, [H], R).
qsort([], []).
qsort([P|T], S) :- part(T, P, A, B), qsort(A, X), qsort(B, Y), append(X, [P|Y], S).
part([], _, [], []).
part([H|T], P, [H|A], B) :- H < P, !, part(T, P, A, B).
part([H|T], P, A, [H|B]) :- part(T, P, A, B).
queens(N, Q) :- findall(I, between(1, N, I), L), queens(L, [], Q).
queens([], Q, Q).
queens(L, S, Q) :- select(X, L, R), safe(X, 1, S), queens(R, [X|S], Q).
safe(_, _, []).
safe(X, D, [Y|T]) :- X =\\= Y + D, X =\\= Y - D, E is D + 1, safe(X, E, T).
hanoi(N, L) :- move(N, a, b, c, L, []).
move(0, _, _, _, L, L) :- !.
move(N, A, B, C, L, R) :- M is N - 1, move(M, A, C, B, L, [A - B|S]), move(M, C, B, A, S, R).
''')

group('write', r"""
write('a b')
writeq('a b')
writeq(['A', b, "x", _])
writeq('don''t')
writeq('a\nb')
writeq('a\\b')
writeq([])
writeq('[]')
writeq({})
writeq('{}'(x))
writeq({a, b})
writeq({- 1})
writeq(;)
writeq(',')
writeq('|')
writeq(!)
writeq('!'(a))
writeq(+)
writeq([+, -, *])
writeq(f(+))
writeq(f(+, -))
writeq(f((a, b)))
writeq(f((a :- b)))
writeq([a, (b, c)])
writeq([(a :- b)])
writeq([a|b])
writeq([a, b|c])
writeq(1 + 2)
writeq(1 + 2 + 3)
writeq(1 + (2 + 3))
writeq((1 + 2) * 3)
writeq(1 * 2 + 3)
writeq(1 - (-1))
writeq(1 - (- 1))
writeq(1 - -1)
writeq(a - (-1))
writeq(- 1)
writeq(-(1))
writeq(-(-(1)))
writeq(-(-1))
writeq(- a)
writeq(-(-(a)))
writeq(-(1 + 2))
writeq(-(1) + 2)
writeq(-1 + 2)
writeq((- 1) ^ 2)
writeq((-1) ^ 2)
writeq(-1 ^ 2)
writeq(-(1 ^ 2))
writeq(-(2) ^ 2)
writeq(-a ^ 2)
writeq((-a) ^ 2)
writeq(2 ^ 3 ^ 4)
writeq((2 ^ 3) ^ 4)
writeq(2 ** 3)
writeq(\ a)
writeq(\ (\ a))
writeq(\+ a)
writeq(\+ (a, b))
writeq(\+ [a])
writeq((a , b))
writeq((a :- b, c))
writeq((a :- b ; c -> d))
writeq(((a :- b) :- c))
writeq((:- a))
writeq((:- a, b))
writeq((?- a))
writeq((a --> b))
writeq((a ; b))
writeq((a -> b ; c))
writeq((a , b ; c))
writeq((a , (b ; c)))
writeq(a = b)
writeq(a \= b)
writeq(a == b)
writeq(a =.. b)
writeq(a is b)
writeq(1 is 2)
writeq(a mod b)
writeq(1 mod 2)
writeq(a rem (b mod c))
writeq(a < b)
writeq(a : b)
writeq(a : b : c)
writeq((a : b) : c)
writeq(a @< b)
writeq(1 << 2)
writeq(1 = :- ) ==> 1=(:-)[] %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
writeq([(:-)])
writeq([:-, a])
writeq(f(:-))
writeq(f(:-, a))
writeq((:-) + a)
writeq(- (-))
writeq(\ (-))
writeq(- - a)
writeq(- - 1)
writeq(1 - 2 - 3)
writeq(1 - (2 - 3))
writeq(f(a, - 1))
writeq(f(- 1, -))
writeq([- 1])
writeq([-1])
writeq(- (1) - 1)
writeq('hello world'(x))
writeq(aB)
writeq('Ab')
writeq('_a')
writeq(a_b1)
writeq('1a')
writeq('')
writeq(@)
writeq(#)
writeq('a.b')
writeq('.')
writeq('.'(a))
writeq('/*') ==> /*[] %% ours writes it as it is
writeq(//)
writeq(f(;, '|', ','))
writeq((a ; b) = c)
writeq([a = b, c])
writeq(f(a = b))
writeq((a = b) = c)
writeq(a = (b = c))
writeq(-(a))
writeq(-(-))
writeq([-])
writeq(-[1])
writeq(-{a})
writeq(-(a, b))
writeq(-(f(a)))
writeq(1 * (2 , 3))
writeq((a , b) * 2)
writeq(* = *) ==> (*)=(*)[] %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
writeq((*) = (*))
writeq(\+ = a) ==> (\+)=a[] %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
writeq(f(\+))
writeq('\t') ==> '	'[] %% ours writes it as it is
writeq('a''b')
writeq("a""b")
writeq(0'a)
writeq(0''')
writeq(0'\n)
writeq('\x41\')
writeq('\101\')
write(f('A', 'b c'))
write((a :- b))
write([a, 'B'])
write(- 1)
write(1 - 1)
write(a : b)
print('A b') ==> 'A b'[] %% print is writeq here
write_canonical('A b') ==> existence_error(procedure,write_canonical/1) %% left out: no room
write_canonical([a, 'B'|c]) ==> existence_error(procedure,write_canonical/1) %% left out: no room
write_canonical(1 + 2) ==> existence_error(procedure,write_canonical/1) %% left out: no room
write_canonical(- 1) ==> existence_error(procedure,write_canonical/1) %% left out: no room
write_canonical({a}) ==> existence_error(procedure,write_canonical/1) %% left out: no room
write_canonical("ab") ==> existence_error(procedure,write_canonical/1) %% left out: no room
writeq('$VAR'(1))
print('$VAR'(1))
print('$VAR'(27))
writeq('$VAR'(x))
write_canonical('$VAR'(1)) ==> existence_error(procedure,write_canonical/1) %% left out: no room
writeq(f(A, B, A))
writeq(dynamic foo) ==> dynamic foo[] %% dynamic is an operator here, as programs write it
writeq((:- dynamic foo)) ==> :-dynamic foo[] %% dynamic is an operator here, as programs write it
writeq(1000000)
writeq(-1000000)
writeq(- 1000000)
writeq(f(,)) ==> SYNTAX
put_char(a)
nl, write(a), nl
write(a), write(b)
tab(3), write(x)
""")

group('operators', r"""
writeq(a ===> b)
writeq(1 ** 2 ** 3)
writeq(op(1, 2, 3))
writeq(likes(tom, wine)), nl, X = (tom likes wine), X =.. L
writeq(not(a)), nl, writeq(not not a)
writeq(not(a, b))
writeq((not a, b))
op(700, foo, bar) ==> domain_error(operator,op(700,foo)) %% one message for both
op(1201, xfx, bar) ==> domain_error(operator,op(1201,xfx)) %% the same
op(X, xfx, bar)
op(700, xfx, 1) ==> type_error(atom,1)
op(700, xfx, ',') ==> permission_error(modify,static_procedure,(',')/2) %% a message that is there already
writeq(aa(1, 2)), writeq(bb(1, 2))
writeq(plus(plus(1, 2), 3)), writeq(plus(1, plus(2, 3)))
writeq((X is_in Y))
writeq(f1(1)), writeq(f1(f1(1)))
writeq(gone(1, 2))
current_op(P, T, mod) ==> existence_error(procedure,current_op/3) %% left out: no room
current_op(P, xfx, is) ==> existence_error(procedure,current_op/3) %% left out: no room
current_op(P, T, -), true ==> existence_error(procedure,current_op/3) %% left out: no room
current_op(P, T, nonesuch) ==> existence_error(procedure,current_op/3) %% left out: no room
current_op(1200, xfx, X) ==> existence_error(procedure,current_op/3) %% left out: no room
findall(X, current_op(700, xfx, X), L), length(L, N), N > 9, L = [], true ==> existence_error(procedure,current_op/3) %% left out: no room
""", """
:- op(700, xfx, ===>).
:- op(200, xfy, **).
:- op(700, xfx, likes).
:- op(900, fy, not).
:- op(700, xfx, [aa, bb]).
:- op(500, yfx, plus).
:- op(700, xfx, is_in).
:- op(200, fx, f1).
:- op(700, xfx, gone).
:- op(0, xfx, gone).
""")

group('read', r"""
READ a
READ f(a,b)
READ f( a , b )
READ [a,b|c]
READ [a|[b|[c|[]]]]
READ {a}
READ {}
READ []
READ [ ]
READ (a)
READ ((a,b))
READ "abc"
READ ""
READ 'a'
READ 'a b'
READ ''
READ 'a''b'
READ 'a\nb'
READ 'a\tb' ==> 'a	b'\n'a	b' %% ours writes it as it is
READ '\\'
READ a+b*c
READ (a+b)*c
READ a-b-c
READ a-(b-c)
READ 2^3^4
READ -1
READ - 1
READ -(1)
READ -a
READ - - a
READ -(-(1))
READ 1 - 1
READ 1-1
READ 1 -1
READ a-1
READ a - 1
READ a -1
READ [-1]
READ [- 1]
READ f(-1)
READ f(- 1)
READ f(-)
READ [-]
READ [-|a]
READ (-)
READ - = a ==> (-)=a\n=(-,a) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ a = - ==> a=(-)\n=(a,-) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ \+a
READ \+ (a,b)
READ \+(a,b)
READ -(a,b)
READ - (a,b)
READ -(2)
READ - (2)
READ -(2)+3
READ - (2)+3
READ -2+3
READ -a+3
READ 1.
READ 0x1f
READ 0'a
READ 0' 
READ 0'\n
READ 0'''
READ 0o17 ==> SYNTAX %% no fractions, and only 0x and 0'
READ 0b11 ==> SYNTAX %% no fractions, and only 0x and 0'
READ 1000000
READ X
READ _
READ f(X,Y,X)
READ _a
READ X1_a
READ a /* comment */
READ a % comment
READ a /* two /* one */
READ (a:-b)
READ (a:-b,c;d->e)
READ (:-a)
READ f(:-)
READ f(a:-b)
READ [a:-b]
READ [a:-b|c:-d]
READ {a:-b}
READ (a,b)
READ (a;b)
READ (a|b) ==> a;b\n;(a,b) %% | between two goals is ; here
READ (a->b)
READ !
READ (!,a)
READ [!]
READ ;
READ (;)
READ f(;)
READ f(,)
READ f(',')
READ f('|')
READ f(|)
READ (a
READ a)
READ [a
READ [a,]
READ [a|b,c]
READ [a|]
READ [|a]
READ f(a
READ f(a,)
READ f()
READ f(,a)
READ f (a)
READ a b
READ 1 2
READ f(a b)
READ a +
READ + a
READ + 1
READ * a
READ a = b = c
READ a :- b :- c
READ (a = b) = c
READ a < b < c
READ - (-)
READ \ - ==> \ (-)\n\(-) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ - \ a
READ \ - 1
READ @
READ @(a)
READ a@b
READ &
READ 'X'
READ 'hello'(a)
READ [a,b](c)
READ X(a)
READ 1(a)
READ "a"(b)
READ {a}(b)
READ a:b:c
READ (a:b):c
READ f(a,b,c,d,e,f,g,h,i,j)
READ [[],[[]],[[],[]]]
READ [a,[b,[c]]]
READ [(a,b)]
READ f((a,b))
READ f((a:-b))
READ mod
READ mod(a,b)
READ a mod b
READ mod mod mod ==> (mod) mod (mod)\nmod(mod,mod) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ is
READ is = is ==> (is)=(is)\n=(is,is) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ [is]
READ [is,mod]
READ - mod
READ f(+,-,*)
READ [+|-]
READ {+}
READ {-}
READ {- 1}
READ -{a}
READ -[a]
READ -"a"
READ - 'a'
READ -'a'
READ -(a)
READ -(a)+b
READ -(-)
READ -(-a)
READ 1 + -1
READ 1 + - 1
READ 1+-1
READ 1*-1
READ 1- -1
READ 1--1
READ a--1
READ a- -b
READ a+-b
READ \+ \+ a
READ \+\+a
READ a\=b
READ a=..b
READ a=\=b
READ a==b
READ a:-b
READ "a ==> SYNTAX %% a line ends the quotes: so ours goes on right there
READ 'a ==> SYNTAX %% a line ends the quotes: so ours goes on right there
READ `a` ==> SYNTAX %% a name in back quotes is not known
READ ` ` ==> SYNTAX %% a name in back quotes is not known
READ a.b
READ '\x41\'
READ '\101\'
READ "\x41\b"
READ 1e
READ 1.5 ==> SYNTAX %% no fractions, and only 0x and 0'
READ 1.5e3 ==> SYNTAX %% no fractions, and only 0x and 0'
READ a.
READ 0'ab
READ 0'
READ 0x ==> 0\n0 %% no fractions, and only 0x and 0'
READ 0b2
READ 0'a+0'b
READ [X|Y]
READ - - - a
READ ---a
READ -(-(-(1)))
READ (- - 1)
READ -(- 1)
READ (:- :- a) ==> :- (:-a)\n:-(:-(a)) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ (:- (:- a))
READ :- a
READ (a:- :-) ==> a:-(:-)\n:-(a,:-) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ (?-)
READ dynamic
READ (dynamic a) ==> dynamic a\ndynamic(a) %% dynamic is an operator here, as programs write it
READ (dynamic a,b) ==> dynamic a,b\ndynamic(','(a,b)) %% dynamic is an operator here, as programs write it
READ (:- dynamic a/1,b/2) ==> :-dynamic a/1,b/2\n:-(dynamic(','(/(a,1),/(b,2)))) %% dynamic is an operator here, as programs write it
READ f(dynamic)
READ [dynamic]
READ (- , -) ==> (-),(-)\n','(-,-) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ (-;-) ==> (-);(-)\n;(-,-) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ (- -> -) ==> (-)->(-)\n->(-,-) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ - + - ==> - + (-)\n-(+(-)) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ - * - ==> (-)*(-)\n*(-,-) %% ours takes an operator by itself, or one that binds a little too loosely, where it can only be meant so
READ (+) - (+)
READ -a*b
READ -(a)*b
READ -(a*b)
READ -1*b
READ (-1)*b
READ - 1*b
READ -a^b
READ (-a)^b
READ -1^2
READ (-1)^2
READ -(1)^2
READ -(1^2)
READ - 1^2
READ 1^(-1)
READ 1^ -1
READ 1^(- 1)
""")

# ---- random questions. Each is made by a function from a random.Random
RANDOM = {}
ATOMS = ['a', 'b', 'foo', "'B c'", '[]', '{}', '+', '-', '*', "','", ';', '!', "''", 'mod', '\\\\+', "'don''t'", ':-']
INFIX = ['+', '-', '*', '//', '^', '**', '=', '<', '=..', 'is', 'mod', ',', ';', '->', ':-', '-->', ':', '==', '@<', '/\\\\', '<<', '|']
PREFIX = ['-', '+', '\\\\', '\\\\+', ':-', '?-']


def quoted(op):
    """An operator's name as a functor. (The file is not a raw string's text: \\\\ is one \\ there)"""
    return {'|': "'|'", ',': "','"}.get(op, op).replace('\\\\', '\\')


def term(rnd, depth, names=('X', 'Y', 'Z')):
    """A random term: a text for a variable, a number or an atom, or (functor's text, arguments ...). '|' is a pair."""
    kind, less = rnd.random(), lambda: term(rnd, depth - 1, names)
    if depth == 0 or kind < .25:
        k = rnd.random()
        if k < .35 and names:
            return rnd.choice(names)
        if k < .6:
            return str(rnd.choice([0, 1, 2, 7, -1, -7, 8191, 8192, -8192, -8193, 100000, -100000]))
        a = quoted(rnd.choice(ATOMS))
        return f'({a})' if re_symbol(a) else a
    if kind < .45:
        parts, out = [less() for _ in range(rnd.randint(1, 3))], less() if rnd.random() < .3 else '[]'
        for part in reversed(parts):
            out = '|', part, out
        return out
    named = lambda op: "'" + quoted(op).strip("'").replace('\\', '\\\\') + "'"
    if kind < .75:
        return named(rnd.choice([o for o in INFIX if o != '|'])), less(), less()
    if kind < .87:
        return named(rnd.choice(PREFIX)), less()
    return (rnd.choice(['f', 'g', "'H'", "'{}'"]), *(less() for _ in range(rnd.randint(1, 1 if kind > .97 else 3))))


def re_symbol(a):
    return a[0] in '+-*;:\\' or a == 'mod'


def show(t):
    """The term's text, in the plain notation: f(a,b)."""
    if isinstance(t, str):
        return t
    if t[0] != '|':
        return f'{t[0]}({",".join(map(show, t[1:]))})'
    out = show(t[1])
    while t[2][0] == '|':
        t = t[2]
        out += ',' + show(t[1])
    return f'[{out}]' if t[2] == '[]' else f'[{out}|{show(t[2])}]'


def endless(a, b):
    """Would making a and b equal put a variable inside itself? Neither system looks for that, and what comes of it cannot be written."""
    value = {}

    def walk(t):
        while isinstance(t, str) and t in value:
            t = value[t]
        return t

    def holds(t, name):
        t = walk(t)
        return t == name if isinstance(t, str) else any(holds(part, name) for part in t[1:])
    todo = [(a, b)]
    while todo:
        x, y = map(walk, todo.pop())
        if x == y:
            continue
        for v, w in ((x, y), (y, x)):
            if isinstance(v, str) and v in 'XYZ':
                if holds(w, v):
                    return True
                value[v] = w
                break
        else:
            if isinstance(x, str) or isinstance(y, str) or x[0] != y[0] or len(x) != len(y):
                return False
            todo += zip(x[1:], y[1:])
    return False


def random_write(rnd):
    return f"writeq({show(term(rnd, 3))})"


def random_unify(rnd):
    while True:
        a, b = term(rnd, 3), term(rnd, 3)
        if rnd.random() < .7:
            a, b = ('f', term(rnd, 2), term(rnd, 2), term(rnd, 1)), ('f', term(rnd, 2), 'X', rnd.choice('XYZ'))
        if not endless(a, b):
            return f'{show(a)} = {show(b)}'


def random_order(rnd):
    return f'msort([{",".join(show(term(rnd, 2, ())) for _ in range(5))}], L)'


def random_copy(rnd):
    t = show(term(rnd, 3))
    return rnd.choice([f'copy_term({t}, C)', f'assertz(rr({t})), rr(R), retract(rr(Q))', f'findall({t}, member(X, [1, k]), L)', f'catch(throw(t({t})), B, true)', f'({t}) =.. L'])


def random_sum(rnd):
    def e(d):
        if d == 0 or rnd.random() < .15:
            return str(rnd.choice([0, 1, 2, 3, 5, 7, 10, 100, 255, 256, 1000, 8191, 8192, 40000, -1, -3, -10, -300, -8192, -9000]))
        op = rnd.choice(['+', '-', '*', '//', 'mod', 'rem', '/\\', '\\/', 'min', 'max', '>>', '<<', '-u', '\\', 'abs'])
        if op in ('min', 'max'):
            return f'{op}({e(d - 1)}, {e(d - 1)})'
        if op in ('-u', '\\', 'abs'):
            return f'{op[0] if op != "abs" else op}({e(d - 1)})'
        if op in ('>>', '<<'):
            return f'({e(d - 1)} {op} {rnd.randint(0, 6)})'
        return f'({e(d - 1)} {op} {e(d - 1)})'
    while True:
        text = e(3)
        try:
            v = value(text)
        except ZeroDivisionError:
            return f'X is {text}'
        if v is not None:
            return f'X is {text}'


def value(text):
    """What a sum comes to, or None if anything in it leaves 32 bits: GNU Prolog counts further than that."""
    import re
    t = re.sub(r'\brem\b|\bmod\b|//', lambda m: {'rem': '@', 'mod': '%', '//': '/'}[m[0]], text)

    class N(int):
        pass
    def f(op):
        def g(a, b=None):
            r = op(int(a), int(b)) if b is not None else op(int(a))
            if not -2**31 <= r < 2**31:
                raise OverflowError
            return N(r)
        return g
    cut = lambda a, b: (abs(a) // abs(b)) * (1 if (a < 0) == (b < 0) else -1)
    for name, op in dict(__add__=lambda a, b: a + b, __sub__=lambda a, b: a - b, __mul__=lambda a, b: a * b, __truediv__=cut, __mod__=lambda a, b: a % b,
                         __matmul__=lambda a, b: a - b * cut(a, b), __and__=lambda a, b: a & b, __or__=lambda a, b: a | b, __rshift__=lambda a, b: a >> b,
                         __lshift__=lambda a, b: a << b, __neg__=lambda a: -a, __invert__=lambda a: ~a, __abs__=abs).items():
        setattr(N, name, f(op))
    t = t.replace('/\\', '&').replace('\\/', '|').replace('\\', '~')
    t = re.sub(r'\d+', lambda m: f'N({m[0]})', t)
    try:
        return eval(t, {'N': N, 'abs': abs, 'min': min, 'max': max})
    except OverflowError:
        return None


RANDOM.update(r_write=random_write, r_unify=random_unify, r_order=random_order, r_copy=random_copy, r_sum=random_sum)
