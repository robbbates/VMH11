% Numbers: primes, factors, Fibonacci's, and the game that always seems to end at 1.
% Ask:  primes(100, L).
%       factors(5040, L).
%       fib(40, F).                  quick, for it learns: see listing(known).

prime(2).
prime(N) :- N > 2, N mod 2 =\= 0, \+ divided(N, 3).
divided(N, D) :- N mod D =:= 0, D < N, !.
divided(N, D) :- D * D < N, E is D + 2, divided(N, E).

primes(Max, L) :- findall(N, (between(2, Max, N), prime(N)), L).

factors(N, L) :- factors(N, 2, L).
factors(1, _, []) :- !.
factors(N, D, [D|L]) :- N mod D =:= 0, !, M is N // D, factors(M, D, L).
factors(N, D, [N]) :- D * D > N, !.
factors(N, D, L) :- E is D + 1, factors(N, E, L).

% Each is the sum of the two before it. What was found once is kept as a fact, and so nothing is added up twice
:- dynamic(known/2).
fib(N, F) :- known(N, F), !.
fib(N, F) :- N < 2, !, F = N.
fib(N, F) :- A is N - 1, B is N - 2, fib(A, X), fib(B, Y), F is X + Y, asserta(known(N, F)).

% Half of an even number, three times an odd one and 1 more. Try: hail(27, L), length(L, N).
hail(1, [1]) :- !.
hail(N, [N|L]) :- (N mod 2 =:= 0 -> M is N // 2 ; M is 3 * N + 1), hail(M, L).

greatest(A, 0, A) :- !.
greatest(A, B, G) :- C is A mod B, greatest(B, C, G).      % the greatest number that divides both
