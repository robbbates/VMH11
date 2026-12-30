% A sum in letters: SEND + MORE = MONEY. Each letter is a digit of its own.
% Ask:  send(L).                     S, E, N, D, M, O, R, Y in this order
%       go.                          writes it as a sum
%       two(T, W, O, F, U, R).       TWO + TWO = FOUR; it has several answers

% It goes from the right, as one does on paper: a column at a time, with what is carried over. So a wrong digit is found out early
send([S, E, N, D, M, O, R, Y]) :-
    M = 1,
    take(D, [0, 2, 3, 4, 5, 6, 7, 8, 9], L1),
    take(E, L1, L2),
    column(D, E, 0, Y, C1), take(Y, L2, L3),
    take(N, L3, L4),
    column(N, R, C1, E, C2), take(R, L4, L5),
    take(O, L5, L6),
    column(E, O, C2, N, C3),
    take(S, L6, _), S > 0,
    column(S, M, C3, O, 1).

% A + B, and C carried over to it, ends in Z, and D is carried on. Here Z may be known and B not
column(A, B, C, Z, D) :- var(B), !, member(D, [0, 1]), B is Z + 10 * D - A - C, B >= 0, B < 10.
column(A, B, C, Z, D) :- N is A + B + C, Z is N mod 10, D is N // 10.

take(X, L, M) :- select(X, L, M).

two(T, W, O, 1, U, R) :-
    take(O, [0, 2, 3, 4, 5, 6, 7, 8, 9], L1),
    column(O, O, 0, R, C1), take(R, L1, L2),
    take(W, L2, L3),
    column(W, W, C1, U, C2), take(U, L3, L4),
    take(T, L4, _),
    column(T, T, C2, O, 1).

go :- send([S, E, N, D, M, O, R, Y]), !,
    write('   '), word([S, E, N, D]),
    write(' + '), word([M, O, R, E]),
    write('= '), word([M, O, N, E, Y]).
word(L) :- forall(member(X, L), write(X)), nl.
