% The towers of Hanoi: a pile of discs goes from one peg to another, one disc at a time, and never a bigger one on a smaller.
% Ask:  hanoi(3).
%       moves(4, left, right, middle, L), length(L, N).
%       between(1, 8, D), moves(D, a, b, c, L), length(L, N).   ; for one more disc

hanoi(N) :-
    moves(N, left, right, middle, L),
    forall(member(A - B, L), (write(A), write(' to '), write(B), nl)).

% To move N discs, move all but the biggest out of its way, then the biggest, and then the others onto it
moves(0, _, _, _, []) :- !.
moves(N, From, To, Other, L) :-
    M is N - 1,
    moves(M, From, Other, To, L1),
    moves(M, Other, To, From, L2),
    append(L1, [From - To|L2], L).
