% A knight goes over the whole board and stands on each square once.
% Ask:  tour(5).                     from the corner, and drawn with the number of each move
%       jump(1/1, S, 8).             ; for each square a knight reaches from the corner
%       tour(6).                     takes longer

jump(X / Y, U / V, N) :-
    member(A / B, [1/2, 2/1, 2/(-1), 1/(-2), -1/(-2), -2/(-1), -2/1, -1/2]),
    U is X + A, U > 0, U =< N,
    V is Y + B, V > 0, V =< N.

% Where can the knight go from S? And from how many of these does it go on to fewest others? Those first: this is Warnsdorff's rule, of 1823.
% Without it, it would search for hours
choices(S, Been, N, L) :-
    findall(K - T, (free(S, Been, N, T), findall(U, free(T, Been, N, U), Us), length(Us, K)), M),
    msort(M, L).
free(S, Been, N, T) :- jump(S, T, N), \+ memberchk(T, Been).

walk(All, _, All, Been, Been) :- !.
walk(K, N, All, [S|Been], W) :-
    choices(S, [S|Been], N, L), member(_ - T, L),
    J is K + 1, walk(J, N, All, [T, S|Been], W).

tour(N) :- All is N * N, walk(1, N, All, [1/1], W), !, reverse(W, R), draw(N, R).

draw(N, W) :- forall(between(1, N, Y), (forall(between(1, N, X), (nth1(K, W, X / Y), !, two(K))), nl)).
two(K) :- (K < 10 -> write('  ') ; write(' ')), write(K).
