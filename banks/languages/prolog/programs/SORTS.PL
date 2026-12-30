% Four ways to put a list in order.
% Ask:  quick([3, 1, 4, 1, 5, 9, 2, 6], L).
%       tree([banana, cherry, apple], L).      names go by the alphabet
%       slow([4, 2, 3, 1], L).       tries all orders until one is right. Give it 7, and see

% quick: the first one splits the others into those before it and those after it
quick([], []).
quick([H|T], S) :-
    split(T, H, Before, After),
    quick(Before, B), quick(After, A),
    append(B, [H|A], S).
split([], _, [], []).
split([X|T], H, [X|B], A) :- X @< H, !, split(T, H, B, A).
split([X|T], H, B, [X|A]) :- split(T, H, B, A).

% insertion: the rest is put in order, and then the first one goes where it belongs
insertion([], []).
insertion([H|T], S) :- insertion(T, R), put_in(H, R, S).
put_in(X, [H|T], [H|S]) :- H @< X, !, put_in(X, T, S).
put_in(X, L, [X|L]).

% tree: they are hung into a tree, smaller ones to the left, and then picked from left to right
tree(L, S) :- hang(L, empty, T), pick(T, [], S).
hang([], T, T).
hang([X|L], T, U) :- add(X, T, V), hang(L, V, U).
add(X, empty, t(empty, X, empty)).
add(X, t(L, Y, R), t(M, Y, R)) :- X @< Y, !, add(X, L, M).
add(X, t(L, Y, R), t(L, Y, S)) :- add(X, R, S).
pick(empty, L, L).
pick(t(L, X, R), Rest, S) :- pick(R, Rest, T), pick(L, [X|T], S).

% slow: this only says what a sorted list is
slow(L, S) :- permutation(L, S), ordered(S), !.
ordered([]).
ordered([_]).
ordered([A, B|T]) :- A @=< B, ordered([B|T]).
