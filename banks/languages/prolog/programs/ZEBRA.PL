% The zebra: five houses in a row, and fifteen things that are known about them. Who drinks water, and who has a zebra?
% Ask:  zebra(Who).
%       water(Who).
%       houses(H), member(house(red, W, _, _, _), H).   who lives in the red one?

% Each house: its colour, who lives in it, the animal, the drink, and the sweets that are eaten there.
% A variable is a thing that is not known yet. Each line below rules out what does not agree with it.
% The order counts for speed only: first what leaves the fewest ways open
houses(H) :-
    H = [house(_, norwegian, _, _, _), house(blue, _, _, _, _), house(_, _, _, milk, _), _, _],     % (the blue one is next to the norwegian's)
    right(house(green, _, _, coffee, _), house(ivory, _, _, _, _), H),
    member(house(red, english, _, _, _), H),
    member(house(yellow, _, _, _, fudge), H),
    next(house(_, _, _, _, fudge), house(_, _, horse, _, _), H),
    member(house(_, ukrainian, _, tea, _), H),
    member(house(_, _, _, juice, liquorice), H),
    member(house(_, japanese, _, _, nougat), H),
    member(house(_, spanish, dog, _, _), H),
    member(house(_, _, snails, _, toffee), H),
    next(house(_, _, _, _, mints), house(_, _, fox, _, _), H).

% A is just to the right of B, and A and B are side by side
right(A, B, [B, A|_]).
right(A, B, [_|T]) :- right(A, B, T).
next(A, B, H) :- right(A, B, H).
next(A, B, H) :- right(B, A, H).

zebra(Who) :- houses(H), member(house(_, Who, zebra, _, _), H).
water(Who) :- houses(H), member(house(_, Who, _, water, _), H).
