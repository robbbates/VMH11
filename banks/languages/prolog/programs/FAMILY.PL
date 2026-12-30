% A family: facts, and rules that follow from them.
% Ask:  grandparent(anna, Who).      ; asks for the next one
%       ancestor(X, eva).            who came before Eva?
%       findall(X, ancestor(X, hugo), L).   all of Hugo's, in a list

parent(anna, bert).     parent(carl, bert).
parent(anna, dora).     parent(carl, dora).
parent(dora, eva).      parent(dora, finn).
parent(bert, greta).    parent(greta, hugo).

woman(anna).  woman(dora).  woman(eva).  woman(greta).

mother(M, C) :- parent(M, C), woman(M).
grandparent(G, C) :- parent(G, P), parent(P, C).
sister(S, X) :- parent(P, S), woman(S), parent(P, X), S \== X.

% An ancestor is a parent, or an ancestor of a parent
ancestor(A, X) :- parent(A, X).
ancestor(A, X) :- parent(P, X), ancestor(A, P).
