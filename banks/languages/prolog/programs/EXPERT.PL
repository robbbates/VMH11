% An expert on animals. It asks what it has to know, says why it asks, and explains how it came to its answer.
% Ask:  go.                          answer with yes. no. or why.   (each with a full stop)
%       go, how(bird).               why was it a bird?
%       listing(rule).               all that it knows

:- dynamic(told/2).

% rule(What follows, from what). One rule for each line: it can be made to know about something else by changing only these
rule(mammal,    [has(fur)]).
rule(mammal,    [gives(milk)]).
rule(bird,      [has(feathers)]).
rule(hunter,    [mammal, eats(meat)]).
rule(hunter,    [has(claws), has(sharp_teeth)]).
rule(tiger,     [hunter, has(stripes)]).
rule(cheetah,   [hunter, has(dark_spots)]).
rule(zebra,     [mammal, has(hooves), has(stripes)]).
rule(giraffe,   [mammal, has(hooves), has(a_long_neck)]).
rule(penguin,   [bird, can(swim), is(black_and_white)]).
rule(ostrich,   [bird, has(a_long_neck), can(run_fast)]).
rule(owl,       [bird, can(fly), eats(mice)]).

animal(X) :- member(X, [tiger, cheetah, zebra, giraffe, penguin, ostrich, owl]).

go :- retractall(told(_, _)), write('Think of an animal.'), nl,
    (animal(X), true(X, [X]) -> write('It is the '), write(X), write('.') ; write('I do not know it.')), nl.

% true(G, Why): G is true if a rule says so and all that the rule wants is true. Why is the list of what is being shown, the newest first
true(G, Why) :- rule(G, _), !, rule(G, L), all(L, Why), !.
true(G, _) :- told(G, A), !, A = yes.
true(G, Why) :- ask(G, Why, A), assertz(told(G, A)), A = yes.
all([], _).
all([G|L], Why) :- true(G, [G|Why]), all(L, Why).

ask(G, Why, A) :- G =.. [V, W], write('It '), write(V), write(' '), write(W), write('?'), nl, read(B), judge(B, G, Why, A).
judge(yes, _, _, yes) :- !.
judge(no, _, _, no) :- !.
judge(why, G, [_, H|T], A) :- !, write('Because I want to know if it is this: '), write(H), nl, ask(G, [_, H|T], A).
judge(_, G, Why, A) :- write('Say yes. or no. or why.'), nl, ask(G, Why, A).

how(G) :- told(G, yes), !, write(G), write(': you told me.'), nl.
how(G) :- rule(G, L), known(L), !, write(G), write(' follows from '), write(L), nl, forall(member(X, L), how(X)).
how(G) :- write(G), write(': no, not that I know.'), nl.
known([]).
known([G|L]) :- (told(G, yes) ; rule(G, M), known(M)), !, known(L).
