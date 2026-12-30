% Prolog in Prolog: four clauses are enough to run a program. With a few more words it tells how it found its answer.
% Ask:  solve(mortal(X)).
%       proof(mortal(X), P), show(P).
%       deep(3, nat(X)).             ; what can be shown in at most 3 steps

:- dynamic([mortal/1, human/1, greek/1, nat/1]).
greek(socrates).
greek(plato).
human(X) :- greek(X).
mortal(X) :- human(X).
nat(0).
nat(s(X)) :- nat(X).

% A goal is true if it is true, if it is two goals and both are, or if there is a clause for it and what that wants is true
solve(true) :- !.
solve((A, B)) :- !, solve(A), solve(B).
solve(H) :- clause(H, B), solve(B).

% The same, and what it did is kept: because(Goal, the proof of what its clause wanted)
proof(true, true) :- !.
proof((A, B), (P, Q)) :- !, proof(A, P), proof(B, Q).
proof(H, because(H, P)) :- clause(H, B), proof(B, P).

show(P) :- show(P, 0).
show(true, _) :- !.
show((P, Q), N) :- !, show(P, N), show(Q, N).
show(because(H, P), N) :- tab(N), write(H), (P == true -> write(', a fact') ; write(', because')), nl, M is N + 3, show(P, M).

% The same, but no deeper than D: so a search without an end has one
deep(_, true) :- !.
deep(D, (A, B)) :- !, deep(D, A), deep(D, B).
deep(D, H) :- D > 0, E is D - 1, clause(H, B), deep(E, B).
