% What Prolog can say for itself. The ROM holds this text, and reads it when the machine is switched on, as it reads any file.
%
% tools/prolog_strip.py takes out the comments and the spaces, and makes the names of variables short, before it goes into the ROM.
% A name that starts with a $ is for this file only. While it is read a $ is a letter, so such names need no quotes here. Nobody can change
% those. Every other predicate here gives way when a program has one of the same name. So what the dialogue needs has a $: a program may have its own write.
% There are no operators to declare here: prolog-names.asm has them. And no --> and no :- alone: only clauses.

% ---- control
once(G) :- call(G), !.
ignore(G) :- G -> true ; true.
forall(A, B) :- \+ (A, \+ B).
not(G) :- \+ G.
A \= B :- \+ A = B.
repeat.
repeat :- repeat.
between(L, H, X) :- integer(X), !, X >= L, X =< H.
between(L, H, X) :- L < H, !, $between(L, H, X).
between(X, X, X).
$between(X, _, X).
$between(L, H, X) :- M is L + 1, between(M, H, X).

% ---- errors. The program calls $err with a number, the thing that was wrong, and the name of what was called
$err(N, X, F, A) :- P = F / A, (nonvar(X), functor(X, Y, Z) ; true), $nth([instantiation_error, type_error(callable, X), type_error(evaluable, Y / Z), type_error(integer, X),
        type_error(atom, X), type_error(compound, X), type_error(list, X), evaluation_error(int_overflow), evaluation_error(zero_divisor),
        permission_error(modify, static_procedure, P), existence_error(procedure, P), representation_error(size), representation_error(length),
        representation_error(operators), existence_error(card, sd), system_error(card), system_error(card_not_formatted), resource_error(directory),
        existence_error(file, X), permission_error(open, file, now), syntax_error('something is missing'), syntax_error('operator or . expected'),
        syntax_error(', or closing bracket expected'), syntax_error('quote not closed')], 1, N, E),
        throw(error(E, P)).


% ---- sums. The machine code knows + - * / // mod rem abs /\ and the comparisons. If it finds another in a call, that call comes here: these do the sums
% that are inside it, and then it is called once more
$sum(G) :- G =.. [F|L], $sums(L, M), H =.. [F|M], call(H).
$sums([], []).
$sums([A|L], [B|M]) :- (compound(A) -> A =.. [F|S], $sums(S, T), C =.. [F|T], $f(C, B) ; A = B), !, $sums(L, M).
$f([X], X).
$f(+ X, X).
$f(\ X, V) :- V is -1 - X.
$f(X \/ Y, V) :- V is X + (Y - (X /\ Y)).
$f(xor(X, Y), V) :- Z is X /\ Y, V is X - Z + (Y - Z).
$f(X << Y, V) :- V is X * 2 ** Y.
$f(X >> Y, V) :- Z is 2 ** Y, V is (X - X mod Z) / Z.
$f(X ** Y, V) :- $pow(Y, X, 1, V).
$f(X ^ Y, V) :- $pow(Y, X, 1, V).
$f(min(X, Y), V) :- X < Y -> V = X ; V = Y.
$f(max(X, Y), V) :- X > Y -> V = X ; V = Y.
$f(sign(X), V) :- V is min(1, max(-1, X)).
$f(random(N), V) :- $seed(S), T is (S * 25173 + 13849) mod 65536, $seed(T), V is T * N // 65536.
$f(X, V) :- $is(V, X).
$pow(0, _, P, P) :- !.
$pow(N, X, P, V) :- N > 0, Q is P * X, M is N - 1, $pow(M, X, Q, V).

% ---- terms
T =.. L :- nonvar(T), !, functor(T, F, N), $args(N, T, [], A), L = [F|A].
T =.. L :- $univ(T, L).
$args(0, _, L, L) :- !.
$args(N, T, L, M) :- $arg(N, T, A), K is N - 1, $args(K, T, [A|L], M).
arg(N, T, A) :- integer(N), !, $arg(N, T, A).
arg(N, T, A) :- functor(T, _, M), between(1, M, N), $arg(N, T, A).
ground(T) :- numbervars(T, 0, 0).
copy_term(A, B) :- findall(A, true, [B]).

% ---- clauses
clause(H, B) :- $cl(H, B, _, 0).
retract((H :- B)) :- !, $cl(H, B, R, 0), $erase(H, R).
retract(H) :- $cl(H, true, R, 0), $erase(H, R).
retractall(H) :- functor(H, N, A), $dyn(N, A), $cl(H, _, R, 0), $erase(H, R), fail.
retractall(_).
dynamic(L) :- $each(L, $dynam).
$dynam(N / A) :- $dyn(N, A).
% $each(L, G): G is called with each thing in L, which is a list, or (A, B, C), or one thing alone
$each(V, G) :- var(V), !, $err(1, 0, G, 1).
$each([], _) :- !.
$each([A|B], G) :- !, $each(A, G), $each(B, G).
$each((A, B), G) :- !, $each(A, G), $each(B, G).
$each(A, G) :- call(G, A).

% ---- lists
append(A, B, C) :- $app(A, B, C).
member(X, [H|T]) :- $mem(T, X, H).
$mem(_, X, X).
$mem([H|T], X, _) :- $mem(T, X, H).
memberchk(X, L) :- member(X, L), !.
length(L, N) :- $len(L, 0, N).
$len(L, M, N) :- var(L), nonvar(N), !, K is N - M, K >= 0, $new(K, L).
$len([], N, N).
$len([_|T], M, N) :- K is M + 1, $len(T, K, N).
$new(0, L) :- !, L = [].
$new(K, [_|T]) :- J is K - 1, $new(J, T).
reverse(L, R) :- $rev(L, [], R).
$rev([], R, R).
$rev([H|T], A, R) :- $rev(T, [H|A], R).
nth0(N, L, X) :- $nth(L, 0, N, X).
nth1(N, L, X) :- $nth(L, 1, N, X).
$nth([H|T], M, N, X) :- nonvar(N), !, $nt(T, H, M, N, X), !.
$nth([H|T], M, N, X) :- $nt(T, H, M, N, X).
$nt(_, X, N, N, X).
$nt([H|T], _, M, N, X) :- K is M + 1, $nt(T, H, K, N, X).
last(L, X) :- $rev(L, [], [X|_]).
select(X, [X|T], T).
select(X, [H|T], [H|R]) :- select(X, T, R).
delete([], _, []).
delete([H|T], X, R) :- H \= X, !, R = [H|S], delete(T, X, S).
delete([_|T], X, R) :- delete(T, X, R).
permutation([], []).
permutation(L, [H|T]) :- select(H, L, R), permutation(R, T).
$app([], L, L).
$app([H|T], L, [H|R]) :- $app(T, L, R).
max_list(L, M) :- msort(L, S), $rev(S, [], [M|_]).
min_list(L, M) :- msort(L, [M|_]).
sum_list([], 0).
sum_list([H|T], S) :- sum_list(T, R), S is R + H.
is_list(L) :- nonvar(L), (L = [] ; L = [_|T], is_list(T)), !.
maplist(_, []).
maplist(G, [A|S]) :- call(G, A), maplist(G, S).
maplist(_, [], []).
maplist(G, [A|S], [B|T]) :- call(G, A, B), maplist(G, S, T).

% sorting: runs of two are merged to runs of four, and so on
msort(L, S) :- (is_list(L) ; $err(7, L, sort, 2)), !, $len(L, 0, N), $sort(N, L, _, S).
$sort(0, L, L, []) :- !.
$sort(1, [X|L], L, [X]) :- !.
$sort(N, L, R, S) :- A is N // 2, B is N - A, $sort(A, L, M, S1), $sort(B, M, R, S2), $merge(S1, S2, S).
$merge([], L, L) :- !.
$merge(L, [], L) :- !.
$merge([A|S], [B|T], [B|U]) :- A @> B, !, $merge([A|S], T, U).
$merge([A|S], T, [A|U]) :- $merge(S, T, U).
sort(L, S) :- msort(L, M), $uniq(M, S).
$uniq([A, B|T], S) :- A == B, !, $uniq([B|T], S).
$uniq([A|T], [A|S]) :- !, $uniq(T, S).
$uniq([], []).

% ---- all answers. bagof has an answer of its own for each way to fill in the variables that are in the goal only: W has those
bagof(T, G, L) :- $bag(T, T, G, L).
$bag(T, V, W ^ G, L) :- !, $bag(T, V + W, G, L).
$bag(T, V, G, L) :- $vars(V, [], X), $vars(G, X, Y), $front(X, Y, W), findall(K - W - T, (G, copy_term(W, K), numbervars(K, 0, _)), A),
        findall(K, member(K - _ - _, A), B), sort(B, C), member(K, C), $same(A, K, W, L).
% $vars(T, L, M): M is L, and in front of it the variables of T that are not in L
$vars(T, L, M) :- var(T), !, (member(V, L), V == T, !, M = L ; M = [T|L]).
$vars(T, L, M) :- functor(T, _, N), $vars(N, T, L, M).
$vars(0, _, L, L) :- !.
$vars(N, T, L, M) :- $arg(N, T, A), $vars(A, L, K), J is N - 1, $vars(J, T, K, M).
% $front(X, Y, W): W is what stands in Y in front of X
$front(X, Y, []) :- X == Y, !.
$front(X, [V|Y], [V|W]) :- $front(X, Y, W).
% $same(A, K, W, L): L is what was found with the key K. (A key is W with its empty variables numbered: so two that differ only in those are the same)
$same([], _, _, []).
$same([J - V - X|A], K, W, L) :- (J == K -> V = W, L = [X|M] ; L = M), $same(A, K, W, M).
setof(T, G, S) :- bagof(T, G, L), sort(L, S).

% ---- letters
atom_codes(A, L) :- nonvar(A), !, $codes(A, L).
atom_codes(A, L) :- $atom(L, A).
char_code(A, C) :- atom_codes(A, [C]).
atom_chars(A, L) :- nonvar(A), !, $codes(A, C), $chars(C, L).
atom_chars(A, L) :- $atom(L, A).
$chars([], []).
$chars([C|S], [A|L]) :- $atom([C], A), $chars(S, L).
number_codes(N, L) :- nonvar(N), !, $codes(N, L).
number_codes(N, L) :- $num(L, N).
atom_number(A, N) :- nonvar(A), !, $codes(A, L), $num(L, N).
atom_number(A, N) :- $codes(N, L), $atom(L, A).
atom_length(A, N) :- $codes(A, L), $len(L, 0, N).
atom_concat(A, B, C) :- nonvar(A), nonvar(B), !, $codes(A, S), $codes(B, T), $app(S, T, L), $atom(L, C).
atom_concat(A, B, C) :- $codes(C, L), $app(S, T, L), $atom(S, A), $atom(T, B).
sub_atom(A, B, N, R, S) :- $codes(A, L), $app(X, Y, L), $len(X, 0, B), $app(Z, W, Y), $len(Z, 0, N), $len(W, 0, R), $atom(Z, S).

% ---- writing. $w(Term, P, Q): P = how loosely it may be bound where it stands.
% (998 is an argument: only there an operator can stand by itself with no brackets.) Q = 0: write, 1: writeq
nl :- $n.
$n :- $put(10).
$put(C) :- put_char(C).
tab(N) :- M is N, forall(between(1, M, _), $put(32)).
write(T) :- $wr(T, 0).
$p(T) :- $wr(T, 0).
print(T) :- $wr(T, 1).
writeq(T) :- $wr(T, 1).
$wr(T, Q) :- $set(134, 5), $w(T, 1200, Q).
$w(T, P, Q) :- P =\= 998, P < 1200, atom(T), $isop(T), !, $lp, $out(T, Q), $put(')').
$w(T, _, Q) :- (var(T) ; atomic(T)), !, $out(T, Q).
$w('$VAR'(N), _, Q) :- integer(N), !, C is 65 + N mod 26, $atom([C], A), $out(A, 0), (N > 25 -> M is N // 26, $set(134, 5), $out(M, 0) ; true).
$w($var(N), _, _) :- !, $out(N, 0).
$w([H|T], _, Q) :- !, $put('['), $w(H, 998, Q), $tail(T, Q), $put(']').
$w({T}, _, Q) :- !, $put('{'), $w(T, 1200, Q), $put('}').
$w(T, P, Q) :- functor(T, F, N), $op(N, F, T, P, Q), !.
$w(T, _, Q) :- T =.. [F|A], $out(F, Q), $put('('), $comma(A, Q), $put(')').
$comma([A|T], Q) :- $w(A, 998, Q), (T = [] ; $put(','), $comma(T, Q)), !.
$tail(T, _) :- T == [], !.
$tail(T, Q) :- nonvar(T), T = [H|S], !, $put(','), $w(H, 998, Q), $tail(S, Q).
$tail(T, Q) :- $put('|'), $w(T, 998, Q).
$op(2, F, T, P, Q) :- $opis(F, 0, R, Y), $arg(1, T, A), $arg(2, T, B), (Y = 32 -> L = R ; L is R - 1), (Y = 16 -> M = R ; M is R - 1),
        $open(R, P), $w(A, L, Q), $sign(F, Q), $w(B, M, Q), $close(R, P).
$op(1, F, T, P, Q) :- $opis(F, 64, R, Y), $arg(1, T, A), (Y = 64 -> M = R ; M is R - 1),
        $open(R, P), $out(F, Q), $set(144, 1), (F = (-), $digit(A) -> $lp, $w(A, 1200, Q), $put(')') ; $w(A, M, Q)), $close(R, P).
% -(1) and -(1^2) keep their brackets: -1 is a number, and -1^2 is (-1)^2
$digit(A) :- integer(A), !, A >= 0.
$digit(A) :- nonvar(A), functor(A, F, 2), $opis(F, 0, _, _), $arg(1, A, B), $digit(B).
$sign(',', _) :- !, $put(',').
$sign(F, Q) :- F @>= a, F @< '{', !, $put(' '), $out(F, Q), $put(' ').
$sign(F, Q) :- $out(F, Q).
$open(R, P) :- R > P -> $lp ; true.
$close(R, P) :- R > P -> $put(')') ; true.

% ---- reading
read(T) :- $read(1, T, _).
op(P, Y, A) :- P >= 0, P < 1201, nonvar(Y), $nth([xfx, xfy, yfx, xfx, fy, fx], 0, N, Y), !, T is N * 16, (A == ',' -> $err(10, 0, A, 2) ; $each(A, $op(P, T))).
op(P, Y, _) :- throw(error(domain_error(operator, op(P, Y)), op / 3)).

get_char(A) :- get_code(C), (C < 0 -> A = end_of_file ; $atom([C], A)).

% ---- grammars. A --> B becomes A(S, R) :- B(S, R): S is the list of words before A has taken its own, and R what is left of it
phrase(G, L) :- phrase(G, L, []).
phrase(G, L, R) :- (nonvar(G) ; $err(1, G, phrase, 3)), !, $body(G, S, T, B), S = L, T = R, call(B).
$body(V, S, R, phrase(V, S, R)) :- var(V), !.
$body((A, B), S, R, (C, D)) :- !, $body(A, S, T, C), $body(B, T, R, D).
$body((A ; B), S, R, (C ; D)) :- !, $body(A, S, R, C), $body(B, S, R, D).
$body((A -> B), S, R, (C -> D)) :- !, $body(A, S, T, C), $body(B, T, R, D).
$body(\+ A, S, R, (\+ C, S = R)) :- !, $body(A, S, _, C).
$body({G}, S, R, (G, S = R)) :- !.
$body(!, S, R, (!, S = R)) :- !.
$body([], S, R, S = R) :- !.
$body([H|T], S, R, S = L) :- !, $app([H|T], R, L).
$body(A, S, R, G) :- $more(A, S, R, G).
$more(A, S, R, G) :- A =.. L, $app(L, [S, R], M), G =.. M.

% ---- reading programs in. A file's name is in capitals, and gets .PL if there is no dot in it
[F|L] :- consult([F|L]).
consult(L) :- $each(L, $consult).
$consult(F) :- (F == user ; see(F)), !, $stamp, repeat, catch($item, E, ($say(E), fail)), !, seen.
$item :- $read(1, T, _), $add(T).
$add(end_of_file) :- !.
$add((:- G)) :- !, $run(G).
$add((?- G)) :- !, $run(G).
$add((A --> B)) :- $more(A, S, R, H), $body(B, S, R, C), !, assertz((H :- C)), fail.
$add(C) :- assertz(C), fail.
$run(G) :- \+ G, $say(failed(G)), fail.
see(F) :- $see(F) -> true ; $err(19, F, see, 1).
save(F) :- tell(F), listing, told.

% ---- showing programs
current_predicate(N / A) :- $preds(0, N, A).
$preds(I, N, A) :- $next(I, J, M, B), (N = M, A = B ; $preds(J, N, A)).
listing :- listing(_).
listing(X) :- (X = N / A ; X = N), !, forall($preds(0, N, A), $list(N, A)).
$list(N, A) :- functor(H, N, A), forall($cl(H, B, _, 0), portray_clause((H :- B))), $n.
portray_clause(C) :- \+ \+ (numbervars(C, 0, _), $clause(C)), $put('.'), $n.
$clause((H :- true)) :- !, $wr(H, 1).
$clause((H :- B)) :- !, $wr(H, 1), $p(' :-'), $goals(B).
$clause(H) :- $wr(H, 1).
$goals((A, B)) :- !, $goals(A), $put(','), $goals(B).
$goals(G) :- $n, tab(4), $w(G, 998, 1).
numbervars(T, N, M) :- var(T), !, T = '$VAR'(N), M is N + 1.
numbervars(T, N, M) :- functor(T, _, A), $number(0, A, T, N, M).
$number(A, A, _, N, N) :- !.
$number(I, A, T, N, M) :- J is I + 1, $arg(J, T, X), numbervars(X, N, L), $number(J, A, T, L, M).

% ---- the dialogue. It never ends: after every question it fails, and that gives all memory back
$go :- catch($ask, E, $say(E)), fail.
$ask :- ($get(104, 0) ; trace), !, $line, $read(0, T, V), $do(T, V).
$do((:- G), V) :- !, $do(G, V).
$do((?- G), V) :- !, $do(G, V).
$do(G, V) :- $cp(B), call(G), $cp(C), $line, $show(V, true), $end(B, C), !, $put('.'), $n.
$do(_, _) :- $line, $p('false.'), $n.
% is that all? If there may be another answer, a key says: ; or the space bar asks for it. A key that is neither, nor Enter, begins the next question
$end(B, B) :- !.
$end(_, _) :- $key(K), (memberchk(K, " ;") -> $p(' ;'), $n, fail ; K > 32 -> $back ; true).
$line :- $get(135, 0), !.
$line :- $n.
$show([], S) :- S == true, !, $p(true).
$show([], _).
$show([N = V|T], S) :- $var(N) = V, !, $show(T, S).
$show([N = V|T], S) :- (S == true ; $put(','), $n), !, $p(N), $p(' = '), $set(134, 5), $w(V, 699, 1), $show(T, false).
% ---- format(F,L): the text F, but ~w is the next term of L, and ~n is a new line. (Any other letter after ~ is taken for w)
format(F) :- format(F, []).
format(F, L) :- (atom(F) -> atom_codes(F, T) ; T = F), $form(T, L).
$form([126, C|T], L) :- (C = 110 -> $n, M = L ; L = [X|M], $p(X)), !, $form(T, M).
$form([C|T], L) :- $put(C), $form(T, L).
$form([], _).
% ---- trace. The cell 104 is 0, or how deep the call is, and 1 more. While it is not 0, a call of a predicate from the program comes here instead. 128 more: the
% next call is let through. Is the choice point after the call the one from before it, then there is no other answer
trace :- $set(104, 1).
notrace :- $set(104, 0).
$trace(G) :- $get(104, D), $port(call, D, G), E is D + 1, F is D + 129,
        ($cp(B), $set(104, F), call(G), $set(104, D), $port(exit, D, G), $cp(C), (B = C, ! ; true ; $port(redo, D, G), $set(104, E), fail)
        ; $set(104, D), $port(fail, D, G), fail).
$port(P, D, G) :- $line, tab(D), $msg(P), $p(': '), $wr(G, 1), $n.
$say(E) :- $set(101, 0), $line, ($ln(N) -> $p('line '), $p(N), $p(': ') ; true), $msg(E), $n.
$msg(error(syntax_error(E), _)) :- !, $p(E).
$msg(error(E, P)) :- !, $msg(E), (E = existence_error(_, _) -> true ; $p(' in '), $wr(P, 1)).
$msg(instantiation_error) :- !, $p('a variable has no value').
$msg(type_error(T, X)) :- !, $wr(X, 1), $p(' is no '), $p(T).
$msg(existence_error(T, X)) :- !, $p('there is no '), $p(T), $put(' '), $wr(X, 1).
$msg(permission_error(_, _, P)) :- !, $wr(P, 1), $p(' cannot be changed').
$msg(E) :- $wr(E, 1).
