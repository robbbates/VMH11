% How steep is a curve? The derivative of a formula, as one does it by the rules, and then made simple.
% Ask:  slope(x^3 + 2*x + 1, S).
%       slope(sin(x)*x, S).
%       slope(x^2, S), at(S, 5, V).  its value where x is 5

slope(F, S) :- d(F, R), simple(R, S), !.

d(x, 1) :- !.
d(C, 0) :- atomic(C), !.
d(A + B, X + Y) :- d(A, X), d(B, Y).
d(A - B, X - Y) :- d(A, X), d(B, Y).
d(A * B, X * B + A * Y) :- d(A, X), d(B, Y).
d(A / B, (X * B - A * Y) / B ^ 2) :- d(A, X), d(B, Y).
d(A ^ N, N * A ^ M * X) :- integer(N), M is N - 1, d(A, X).
d(sin(A), cos(A) * X) :- d(A, X).
d(cos(A), - (sin(A) * X)) :- d(A, X).
d(exp(A), exp(A) * X) :- d(A, X).

% First the parts are made simple, and then the whole
simple(F, S) :- F =.. [Op, A, B], !, simple(A, X), simple(B, Y), G =.. [Op, X, Y], rule(G, S).
simple(F, S) :- F =.. [Op, A], !, simple(A, X), S =.. [Op, X].
simple(F, F).

rule(A + 0, A) :- !.
rule(0 + A, A) :- !.
rule(A - 0, A) :- !.
rule(_ * 0, 0) :- !.
rule(0 * _, 0) :- !.
rule(A * 1, A) :- !.
rule(1 * A, A) :- !.
rule(A ^ 1, A) :- !.
rule(_ ^ 0, 1) :- !.
rule(0 / _, 0) :- !.
rule(A * (B * C), S) :- integer(A), integer(B), !, D is A * B, rule(D * C, S).
rule(F, V) :- F =.. [_, A, B], integer(A), integer(B), F \= _ / _, !, V is F.
rule(F, F).

at(F, X, V) :- put(F, X, G), V is G.
put(x, X, X) :- !.
put(F, X, G) :- F =.. [Op|L], L \== [], !, all(L, X, M), G =.. [Op|M].
put(F, _, F).
all([], _, []).
all([F|L], X, [G|M]) :- put(F, X, G), all(L, X, M).
