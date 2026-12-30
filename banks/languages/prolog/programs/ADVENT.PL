% A small adventure. The world is nothing but facts, and what you do changes them.
% Ask:  start.                       then go(north). take(lamp). and so on, each as a question
%       look.                        where am I, and what is here?
%       at(What, Where).             ; and you have looked behind the stage

:- dynamic([at/2, here/1, open/1, lit/1]).

% The places, and the ways between them
place(shed,   'You are in a shed. It smells of oil. The door is to the north.').
place(yard,   'You are in a yard with a well. To the south is a shed, to the east a tower.').
place(well,   'You are at the bottom of a dry well. A passage leads east.').
place(vault,  'You are in a vault under the tower. A way leads west, and stairs lead up.').
place(tower,  'You are in the tower. A window looks over the hills. Stairs lead down, and the door is to the west.').

way(shed, north, yard).       way(yard, south, shed).
way(yard, down, well).        way(well, up, yard).
way(well, east, vault).       way(vault, west, well).
way(yard, east, tower).       way(tower, west, yard).
way(vault, up, tower).        way(tower, down, vault).

start :- retractall(at(_, _)), retractall(here(_)), retractall(open(_)), retractall(lit(_)),
    assertz(here(shed)),
    assertz(at(lamp, shed)), assertz(at(rope, shed)), assertz(at(key, vault)), assertz(at(crown, tower)),
    write('Find the crown, and bring it to the shed.'), nl, look.

look :- here(P), dark(P), !, write('It is too dark to see anything.'), nl.
look :- here(P), place(P, Text), write(Text), nl, forall(at(X, P), (write('There is a '), write(X), write(' here.'), nl)).

dark(P) :- member(P, [well, vault]), \+ (lit(lamp), at(lamp, me)).

go(Way) :- here(P), way(P, Way, Q), !, pass(P, Q).
go(_) :- write('There is no way there.'), nl.

% What stands in the way, and else you are there
pass(yard, well) :- \+ at(rope, me), !, write('The well is deep, and you have no rope.'), nl.
pass(_, tower) :- \+ open(tower), !, write('The door of the tower is locked.'), nl.
pass(vault, _) :- dark(vault), !, write('You bump into a wall in the dark.'), nl.
pass(_, Q) :- retract(here(_)), assertz(here(Q)), look, won.

take(X) :- here(P), \+ dark(P), retract(at(X, P)), !, assertz(at(X, me)), write('You have the '), write(X), write('.'), nl.
take(_) :- write('You see no such thing here.'), nl.

drop(X) :- retract(at(X, me)), !, here(P), assertz(at(X, P)), write('Dropped.'), nl, won.
drop(_) :- write('You do not have that.'), nl.

light(lamp) :- at(lamp, me), !, retractall(lit(_)), assertz(lit(lamp)), write('The lamp burns.'), nl, look.
light(_) :- write('That does not burn.'), nl.

unlock(tower) :- at(key, me), here(P), member(P, [yard, vault]), !, assertz(open(tower)), write('The lock turns.'), nl.
unlock(_) :- write('With what, and where?'), nl.

have :- forall(at(X, me), (write(X), nl)).

won :- here(shed), (at(crown, me) ; at(crown, shed)), !, write('The crown is safe. You have won!'), nl.
won.
