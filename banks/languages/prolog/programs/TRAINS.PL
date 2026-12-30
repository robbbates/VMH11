% A railway: which way from one town to another, and which is the shortest?
% Ask:  way(delft, bern, W, Km).     ; for another way
%       best(delft, bern, W, Km).
%       setof(T, K ^ line(paris, T, K), L).    where can one go from Paris?

% The track, and how long it is. (Rounded, and only some of it)
track(delft, brussels, 160).
track(brussels, paris, 310).
track(brussels, cologne, 220).
track(delft, cologne, 260).
track(cologne, basel, 490).
track(paris, basel, 520).
track(paris, lyon, 430).
track(lyon, geneva, 160).
track(geneva, bern, 160).
track(basel, bern, 110).

% Trains go both ways
line(A, B, K) :- track(A, B, K).
line(A, B, K) :- track(B, A, K).

% A way never comes to the same town twice. It is collected backwards, for a list grows at its front
way(A, B, W, Km) :- go_on(A, B, [A], R, 0, Km), reverse(R, W).
go_on(B, B, Been, Been, Km, Km).
go_on(A, B, Been, W, K, Km) :-
    line(A, C, L), \+ member(C, Been),
    M is K + L, go_on(C, B, [C|Been], W, M, Km).

% setof puts them in order, and Km - W is in the order of Km
best(A, B, W, Km) :- setof(K - V, way(A, B, V, K), [Km - W|_]).
