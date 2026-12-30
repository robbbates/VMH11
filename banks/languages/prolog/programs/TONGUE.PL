% A small language that nobody speaks, and English. The same grammar goes both ways.
% Ask:  translate([duri, kesa, miron], E).
%       translate(X, [the, child, sees, the, fox]).
%       translate(X, E).             ; for all eight there are

% In this language the verb comes first, and a noun has another ending when something is done to it. What a sentence means is does(Verb, Who, Whom)
sentence(does(V, S, O)) --> verb(V), noun(S), object(O).

verb(sees)    --> [neva].       verb(follows) --> [duri].
noun(fox)     --> [kesa].       noun(child)   --> [miro].
object(fox)   --> [kesan].      object(child) --> [miron].

english(does(V, S, O)) --> [the, S, V, the, O].

translate(Ours, English) :- phrase(sentence(M), Ours), phrase(english(M), English).
