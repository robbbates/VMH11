% Noughts and crosses. It looks at every game that can follow, and so it never loses.
% Ask:  play.                        you are x. Say a square from 1 to 9 and a full stop
%       won(x, [x,x,x, 4,o,o, 7,8,9]).
%       best(o, [x,2,x, 4,o,6, 7,8,9], M, V).  where should o go?

% A board is a list of nine: x, o, or the number of a square that is free
won(P, [A, B, C, D, E, F, G, H, I]) :- three(P, A, B, C, D, E, F, G, H, I), !.
three(P, P, P, P, _, _, _, _, _, _).
three(P, _, _, _, P, P, P, _, _, _).
three(P, _, _, _, _, _, _, P, P, P).
three(P, P, _, _, P, _, _, P, _, _).
three(P, _, P, _, _, P, _, _, P, _).
three(P, _, _, P, _, _, P, _, _, P).
three(P, P, _, _, _, P, _, _, _, P).
three(P, _, _, P, _, P, _, P, _, _).

other(x, o).
other(o, x).

% The board after P has gone to the square N
move(P, N, [N|T], [P|T]).
move(P, N, [H|T], [H|U]) :- move(P, N, T, U).
free(N, B) :- member(N, B), integer(N).

% What is the board worth for P, who has just moved? 1 won, 0 a draw, -1 lost. The other one will take what is best for them
worth(P, B, 1) :- won(P, B), !.
worth(_, B, 0) :- \+ free(_, B), !.
worth(P, B, V) :- other(P, Q), best(Q, B, _, W), V is - W.

% The first move that wins is good enough, and if there is none, the best of all
best(P, B, N, V) :- free(N, B), move(P, N, B, C), won(P, C), !, V = 1.
best(P, B, N, V) :- findall(N, free(N, B), L), pick(L, P, B, -2, 0, V, N).
pick([], _, _, V, N, V, N).
pick([N|L], P, B, V, M, Vb, Nb) :- move(P, N, B, C), worth(P, C, W),
    (W =:= 1 -> Vb = W, Nb = N ; W > V -> pick(L, P, B, W, N, Vb, Nb) ; pick(L, P, B, V, M, Vb, Nb)).

play :- turn([1, 2, 3, 4, 5, 6, 7, 8, 9]).
turn(B) :- show(B), write('Your square?'), nl, read(N),
    (free(N, B), move(x, N, B, C) -> true ; write('That one is not free.'), nl, C = none), !, reply(C, B).
reply(none, B) :- !, turn(B).
reply(B, _) :- won(x, B), !, show(B), write('You have won!'), nl.
reply(B, _) :- \+ free(_, B), !, show(B), write('A draw.'), nl.
reply(B, _) :- first(B, N), move(o, N, B, C), write('I take '), write(N), nl,
    (won(o, C) -> show(C), write('I have won.'), nl ; turn(C)).

% Its first answer is known: the middle, or else a corner. All later ones are worked out
first(B, 5) :- length(B, 9), findall(N, free(N, B), L), length(L, 8), member(5, L), !.
first(B, 1) :- findall(N, free(N, B), L), length(L, 8), !.
first(B, N) :- best(o, B, N, _).

show([]) :- !.
show([A, B, C|T]) :- write(A), write(' '), write(B), write(' '), write(C), nl, show(T).
