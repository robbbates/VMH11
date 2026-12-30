% A farmer has a wolf, a goat and a cabbage, and a boat that holds one of them beside the farmer. The wolf eats the goat, and the goat eats the
% cabbage, if they are left alone.
% Ask:  go.
%       plan(P), length(P, N).       ; for another way
%       bad(state(l, r, r, l)).      is it bad if wolf and goat are over there alone?

% Where they are, l or r: state(Farmer, Wolf, Goat, Cabbage)
over(l, r).
over(r, l).

% A crossing: who goes with the farmer, and what it leads to
cross(state(X, X, G, C), wolf,    state(Y, Y, G, C)) :- over(X, Y).
cross(state(X, W, X, C), goat,    state(Y, W, Y, C)) :- over(X, Y).
cross(state(X, W, G, X), cabbage, state(Y, W, G, Y)) :- over(X, Y).
cross(state(X, W, G, C), nobody,  state(Y, W, G, C)) :- over(X, Y).

bad(state(F, X, X, _)) :- over(F, X).    % the wolf and the goat without the farmer
bad(state(F, _, X, X)) :- over(F, X).    % the goat and the cabbage

% From one state to the end, and never to a state where they have been before
way(state(r, r, r, r), _, []).
way(S, Been, [Who|P]) :-
    cross(S, Who, T),
    \+ bad(T),
    \+ member(T, Been),
    way(T, [T|Been], P).

plan(P) :- S = state(l, l, l, l), way(S, [S], P).

go :- plan(P), !, forall(member(Who, P), (write('The farmer crosses with '), write(Who), nl)).
