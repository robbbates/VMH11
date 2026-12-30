% Two jugs, one of 5 litres and one of 3, a tap and a drain. How do you get 4 litres?
% Ask:  go(4).
%       measure(1, P), length(P, N). the shortest way to 1 litre
%       step(5/0, How, S).           ; for all that can be done with a full jug and an empty one

size(5, 3).

% What the jugs hold is A/B. What can be done, and what they hold then
step(_/B, 'fill the big one', A/B) :- size(A, _).
step(A/_, 'fill the small one', A/B) :- size(_, B).
step(_/B, 'empty the big one', 0/B).
step(A/_, 'empty the small one', A/0).
step(A/B, 'pour the big one into the small one', C/D) :- size(_, M), T is min(A, M - B), T > 0, C is A - T, D is B + T.
step(A/B, 'pour the small one into the big one', C/D) :- size(M, _), T is min(B, M - A), T > 0, C is A + T, D is B - T.

% All that can be reached in one step, then all in two, and so on: so the first way that is found is a shortest one.
% Each thing in the queue is what the jugs hold, and how it came to that, backwards
measure(N, P) :- search([0/0 - []], [0/0], N, R), !, reverse(R, P).

search([A/B - P|_], _, N, P) :- (A =:= N ; B =:= N).
search([S - P|Queue], Seen, N, R) :-
    findall(T - [How|P], (step(S, How, T), \+ member(T, Seen)), New),
    findall(T, member(T - _, New), Ts),
    append(Seen, Ts, Seen2),
    append(Queue, New, Queue2),
    search(Queue2, Seen2, N, R).

go(N) :- measure(N, P), forall(member(How, P), (write(How), nl)).
