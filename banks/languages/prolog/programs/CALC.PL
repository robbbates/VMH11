% A grammar that reads sums out of a text, and works them out. It looks at letters, where TONGUE.PL looks at words.
% Ask:  calc("2 + 3 * (4 - 1)", V).
%       tree("2+3*4", T).            what stands behind the sum
%       roman(N, "MCMLXXVII").

calc(Text, V) :- tree(Text, T), V is T.
tree(Text, T) :- phrase(sum(T), Text), !.

% A sum is a product, and then perhaps more of them with + or - between. What there is so far goes along, for 9-3-2 is (9-3)-2
sum(T) --> product(A), more_sum(A, T).
more_sum(A, T) --> gap, "+", product(B), more_sum(A + B, T).
more_sum(A, T) --> gap, "-", product(B), more_sum(A - B, T).
more_sum(T, T) --> gap.
product(T) --> factor(A), more_product(A, T).
more_product(A, T) --> gap, "*", factor(B), more_product(A * B, T).
more_product(A, T) --> gap, "/", factor(B), more_product(A // B, T).
more_product(T, T) --> [].
factor(T) --> gap, "(", sum(T), gap, ")".
factor(- T) --> gap, "-", factor(T).
factor(N) --> gap, digits(L), { L \== [], number_codes(N, L) }.

digits([D|L]) --> [D], { D >= 48, D =< 57 }, !, digits(L).
digits([]) --> [].
gap --> " ", !, gap.
gap --> [].

% Roman numbers: the same way, with a value for each piece, from the biggest down
roman(N, Text) :- phrase(pieces(N), Text), !.
pieces(N) --> piece(V), pieces(M), { N is V + M }.
pieces(0) --> [].
piece(1000) --> "M".    piece(900) --> "CM".    piece(500) --> "D".    piece(400) --> "CD".
piece(100) --> "C".     piece(90) --> "XC".     piece(50) --> "L".     piece(40) --> "XL".
piece(10) --> "X".      piece(9) --> "IX".      piece(5) --> "V".      piece(4) --> "IV".      piece(1) --> "I".
