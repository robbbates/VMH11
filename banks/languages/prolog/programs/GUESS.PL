% Twenty questions that learns: it guesses your animal, and if it is wrong it asks how to do better next time.
% Ask:  play.                        answer yes. or no.
%       listing(tree).               what it has learned
%       save('GUESS2.PL').           all of it goes on the card, with what it learned

:- dynamic(tree/1).
% ask(Question, if yes, if no), or the name of an animal
tree(ask('Can it fly?', sparrow, ask('Does it live in water?', trout, dog))).

play :- write('Think of an animal.'), nl, tree(T), walk(T, U), retract(tree(T)), assertz(tree(U)), !.

% Down the tree by the answers. What comes back is the tree with what is new in it
walk(ask(Q, Y, N), ask(Q, Y1, N1)) :- !, question(Q, A), (A = yes -> walk(Y, Y1), N1 = N ; walk(N, N1), Y1 = Y).
walk(X, T) :- write('Is it this: '), write(X), question('?', A), learn(A, X, T).

learn(yes, X, X) :- write('I thought so.'), nl.
learn(no, X, ask(Q, New, X)) :-
    write('What is it, then? (One word in small letters, and a full stop)'), nl, read(New),
    write('Which question has the answer yes for it, and no for the other? (In quotes, like ''Has it a tail?''.)'), nl, read(Q),
    write('Thank you.'), nl.

question(Q, A) :- write(Q), nl, read(B), (member(B, [yes, no]) -> A = B ; write('Please say yes. or no.'), nl, question(Q, A)).
