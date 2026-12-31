; GPS.LSP: the General Problem Solver. Tell it how things are and how you want them, and it
; finds out what to do, in what order.
;
; (demo) starts it. Then try (solve maze '(5) '(16)), and make a problem of your own.
;
; Newell and Simon wrote the first GPS in 1957. This one is after Peter Norvig's, in his book
; Paradigms of Artificial Intelligence Programming, chapter 4. Copyright (c) 2018 Peter
; Norvig, MIT licence: see NORVIG.TXT, which goes with this file.
;
; How it thinks: "I want this. What brings it about? And what do I need for that?" So it
; starts at the end and works back, until it needs only what is there already.

; An action is a list of four: its name, what it needs, what is true after it, and what is
; not true any more. A state is a list of what is true now.
(define (needs a) (cadr a))
(define (adds a) (caddr a))
(define (ends a) (car (cdr (cddr a))))

; The things of l that are not in the list out.
(define (minus l out)
  (cond ((null l) nil)
        ((member (car l) out) (minus (cdr l) out))
        (t (cons (car l) (minus (cdr l) out)))))

(define (all-in few many)
  (cond ((null few) t)
        ((member (car few) many) (all-in (cdr few) many))))

; Bring about every goal in goals. It comes to the state afterwards, or to nil if there is no
; way. The last question is whether a later goal has spoiled an earlier one.
(define (get-all actions state goals wanted)
  (let ((after (one-by-one actions state goals wanted)))
    (if (all-in goals after) after nil)))

(define (one-by-one actions state goals wanted)
  (cond ((null state) nil)
        ((null goals) state)
        (t (one-by-one actions (get actions state (car goals) wanted)
                       (cdr goals) wanted))))

; Bring about one goal. wanted is the list of the goals that we are in the middle of: to want
; one of those again is to go round in a circle, and there is no use in that.
(define (get actions state goal wanted)
  (cond ((member goal state) state)
        ((member goal wanted) nil)
        (t (find-way actions actions state goal wanted))))

; Go through the actions that are left to try, until one brings the goal about.
(define (find-way left actions state goal wanted)
  (cond ((null left) nil)
        ((and (member goal (adds (car left)))
              (act (car left) actions state goal wanted)))
        (t (find-way (cdr left) actions state goal wanted))))

; Do the action a, after bringing about what it needs. That it was done goes in the state too,
; as (do it), and so the state holds the whole plan in the end.
(define (act a actions state goal wanted)
  (let ((ready (get-all actions state (needs a) (cons goal wanted))))
    (if ready
        (cons (list 'do (car a)) (append (adds a) (minus ready (ends a))))
        nil)))

; The things in the state that are (do something), the first one first.
(define (show-plan state)
  (cond ((null state) nil)
        (t (show-plan (cdr state))
           (if (and (not (atom (car state))) (eq (car (car state)) 'do))
               (print (cadr (car state)))
               nil))))

(define (solve actions state goals)
  (let ((after (get-all actions (cons '(start) state) goals nil)))
    (if after (progn (show-plan after) 'done) 'no-way)))

; ---- A hungry monkey, a chair, and bananas that hang too high. Its hands hold a ball
(define monkey
  '((climb-on-the-chair (chair-in-the-middle in-the-middle on-the-floor)
                        (at-the-bananas on-the-chair) (in-the-middle on-the-floor))
    (push-the-chair-to-the-middle (chair-at-the-door at-the-door)
                        (chair-in-the-middle in-the-middle) (chair-at-the-door at-the-door))
    (walk-to-the-middle (at-the-door on-the-floor) (in-the-middle) (at-the-door))
    (grasp-the-bananas (at-the-bananas empty-hands) (has-bananas) (empty-hands))
    (drop-the-ball (has-ball) (empty-hands) (has-ball))
    (eat-the-bananas (has-bananas) (empty-hands fed) (has-bananas hungry))))

(define start '(at-the-door on-the-floor has-ball hungry chair-at-the-door))

; ---- A maze of 25 squares, in rows of five. Each pair is two squares with no wall between
(define doors
  '((1 2) (2 3) (3 4) (4 9) (9 14) (9 8) (8 7) (7 12) (12 13) (12 11) (11 6) (11 16)
    (16 17) (17 22) (21 22) (22 23) (23 18) (23 24) (24 19) (19 20) (20 15) (15 10)
    (10 5) (20 25)))

; Each door makes two actions: through it, and back.
(define (step a b) (list (list 'from a 'to b) (list a) (list b) (list a)))
(define (steps doors)
  (if (null doors) nil
      (let ((a (car (car doors))) (b (cadr (car doors))))
        (cons (step a b) (cons (step b a) (steps (cdr doors)))))))
(define maze (steps doors))

(define (say line) (princ line) (terpri))
(define (demo)
  (say "The monkey is hungry. What does it do?")
  (print (solve monkey start '(fed)))
  (say "From square 1 of the maze to square 25:")
  (solve maze '(1) '(25)))
