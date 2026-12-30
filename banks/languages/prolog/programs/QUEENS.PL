% Queens on a chess board, so that none can take another.
% Ask:  queens(8, Q).                ; for the next way
%       show(8).                     draws the first one
%       findall(Q, queens(6, Q), L). all of them on a board of 6 by 6

% Q has a number for each column: the row where its queen stands
queens(N, Q) :- numbers(1, N, Rows), place(Rows, [], Q).

numbers(N, N, [N]) :- !.
numbers(M, N, [M|T]) :- K is M + 1, numbers(K, N, T).

% One queen after the other: a row that is still free, and none of those that stand may take her
place([], Q, Q).
place(Rows, Done, Q) :-
    select(Row, Rows, Others),
    safe(Row, 1, Done),
    place(Others, [Row|Done], Q).

% The one D columns away must not be on the same slanting line
safe(_, _, []).
safe(Row, D, [Other|T]) :-
    Row =\= Other + D, Row =\= Other - D,
    E is D + 1, safe(Row, E, T).

show(N) :- queens(N, Q), !, forall(member(Row, Q), line(Row, N)).
line(Row, N) :- forall(between(1, N, K), (K =:= Row -> write(' Q') ; write(' .'))), nl.
