% A map in four colours: no two countries that touch have the same one.
% Ask:  map(M).                      ; for another way
%       findall(M, map(M), L), length(L, N).    how many ways? (It takes a while)
%       map([be - red, fr - yellow|Rest]).     what are the others, if two are given?

colour(red).  colour(green).  colour(blue).  colour(yellow).

% Two that touch: both have a colour, and not the same one
touch(X, Y) :- colour(X), colour(Y), X \== Y.

% Belgium, France, Germany, Luxembourg, the Netherlands, Switzerland, Italy and Austria
map([be - B, fr - F, de - D, lu - L, nl - N, ch - S, it - I, at - A]) :-
    touch(F, B), touch(F, D), touch(B, D),
    touch(L, B), touch(L, F), touch(L, D),
    touch(N, B), touch(N, D),
    touch(S, F), touch(S, D),
    touch(I, F), touch(I, S),
    touch(A, D), touch(A, S), touch(A, I).
