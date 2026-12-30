% Eliza listens, and turns what you say into a question. After an idea of Joseph Weizenbaum, 1966; the words are our own.
% Ask:  eliza.                       then write to it, a line at a time, and bye at the end
%       answer([i, am, tired], A).
%       listing(rule).               all that it knows

eliza :- write('Hello. How are you today?'), nl,
    sentence(_),                    % (what is left of the line with the question: nothing)
    repeat,
    sentence(S),
    (S = [bye|_] -> write('Goodbye. It was good to talk to you.'), nl
    ; answer(S, A), forall(member(W, A), (write(W), write(' '))), nl, fail), !.

% rule(What is said, what is answered). A word in capitals here is any number of words. The first rule that fits is taken
rule([X, i, am, Y],         ['How', long, have, you, been, Y, ?]).
rule([X, i, feel, Y],       ['Do', you, often, feel, Y, ?]).
rule([X, i, want, Y],       ['What', would, it, mean, to, you, if, you, got, Y, ?]).
rule([X, i, can, not, Y],   ['How', do, you, know, that, you, can, not, Y, ?]).
rule([X, my, Y],            ['Tell', me, more, about, your, Y, '.']).
rule([X, because, Y],       ['Is', that, the, real, reason, ?]).
rule([X, you, are, Y],      ['What', makes, you, think, i, am, Y, ?]).
rule([X, computer, Y],      ['Do', computers, worry, you, ?]).
rule([X, always, Y],        ['Can', you, think, of, one, case, ?]).
rule([yes, X],              ['You', seem, quite, sure, '.']).
rule([no, X],               ['Why', not, ?]).
rule([],                    ['I', am, listening, '.']).
rule([X],                   ['Please', go, on, '.']).

answer(S, A) :- rule(Said, Reply), fits(Said, S), !, fill(Reply, A).

% A variable takes some of the words, none at first, and then one more each time that the rest does not fit
fits([], []).
fits([V|T], S) :- var(V), !, append(V, R, S), fits(T, R).
fits([W|T], [W|R]) :- fits(T, R).

% The reply, with the words that a variable took. You and I change places in them
fill([], []).
fill([L|T], A) :- is_list(L), !, turn(L, M), fill(T, R), append(M, R, A).
fill([W|T], [W|R]) :- fill(T, R).
turn([], []).
turn([W|T], [V|R]) :- (other(W, V) -> true ; V = W), turn(T, R).
other(i, you).   other(me, you).   other(my, your).   other(am, are).   other(you, i).   other(your, my).

% A line from the keyboard as a list of words, in small letters. All that is no letter only parts them
sentence(S) :- get_code(C), words(C, S).
words(C, []) :- line_end(C), !.
words(C, [W|S]) :- letter(C, L), !, rest(D, T), atom_codes(W, [L|T]), words(D, S).
words(_, S) :- get_code(C), words(C, S).
rest(E, T) :- get_code(C), (letter(C, L) -> T = [L|U], rest(E, U) ; T = [], E = C).
letter(C, C) :- C >= 97, C =< 122.
letter(C, L) :- C >= 65, C =< 90, L is C + 32.
line_end(10).   line_end(13).   line_end(-1).
