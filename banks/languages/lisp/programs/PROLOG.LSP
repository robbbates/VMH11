; PROLOG.LSP: a small Prolog, written in Lisp. ROM bank 6 has a big one.
;
; Say what is true with <- and ask with ?- . What you do not know has a ' in front of it.
;
;   (<- (likes ada lisp))                       ada likes lisp
;   (<- (likes ada 'x) (made-of-chips 'x))      ada likes x if x is made of chips
;   (?- (likes ada 'what))                      what does ada like?
;   (?- (grandparent tom 'who))                 who has tom for a grandparent?
;   (?- (join 'a 'b (1 2 3)))                   which two lists make (1 2 3)?
;
; After Peter Norvig's, in his book Paradigms of Artificial Intelligence Programming, chapter
; 11. Copyright (c) 2018 Peter Norvig, MIT licence: see NORVIG.TXT, which goes with this file.
; His unknowns are written ?x. Here a program cannot look inside a name, so ours are 'x: that
; is short for (quote x), which is a list, and a list can be looked into.

; ---- Making two things the same
; What is known so far is a list of pairs: an unknown, and what it is. When two things can not
; be made the same, the word no takes the place of that list.
(define (unknown x) (and (not (atom x)) (eq (car x) 'quote)))

(define (same x y known)
  (cond ((eq known 'no) 'no)
        ((equal x y) known)
        ((unknown x) (settle x y known))
        ((unknown y) (settle y x known))
        ((or (atom x) (atom y)) 'no)
        (t (same (cdr x) (cdr y) (same (car x) (car y) known)))))

; The unknown u has to be x. If something is known about either, that has to agree.
(define (settle u x known)
  (let ((old (assoc u known)) (other (and (unknown x) (assoc x known))))
    (cond (old (same (cdr old) x known))
          (other (same u (cdr other) known))
          (t (cons (cons u x) known)))))

; ---- Finding every answer
(define rules nil)
(define count 0)

; Every time that a rule is used its unknowns get a number, so that the x in it is not the
; same x as in another rule.
(define (fresh x)
  (cond ((unknown x) (list 'quote (cadr x) count))
        ((atom x) x)
        (t (cons (fresh (car x)) (fresh (cdr x))))))

; Each way to make one goal true, as a list of what is known then.
(define (prove goal known) (try goal known rules))
(define (try goal known left)
  (cond ((null left) nil)
        ((eq (car goal) (car (car (car left))))
         (setq count (+ count 1))
         (let ((rule (fresh (car left))))
           (append (prove-all (cdr rule) (same goal (car rule) known))
                   (try goal known (cdr left)))))
        (t (try goal known (cdr left)))))

; Each way to make all the goals true: every way for the first, and with that the others.
(define (prove-all goals known)
  (cond ((eq known 'no) nil)
        ((null goals) (list known))
        (t (go-on (cdr goals) (prove (car goals) known)))))
(define (go-on goals ways)
  (if (null ways) nil
      (append (prove-all goals (car ways)) (go-on goals (cdr ways)))))

; ---- Showing them
(define (filled x known)
  (cond ((and (unknown x) (assoc x known)) (filled (cdr (assoc x known)) known))
        ((or (atom x) (unknown x)) x)
        (t (cons (filled (car x) known) (filled (cdr x) known)))))

(define (unknowns x found)
  (cond ((unknown x) (if (member x found) found (cons x found)))
        ((atom x) found)
        (t (unknowns (car x) (unknowns (cdr x) found)))))

(define (show-one names known)
  (cond ((null names) (terpri))
        (t (princ (cadr (car names))) (princ " = ") (princ (filled (car names) known))
           (princ "  ") (show-one (cdr names) known))))
(define (show names ways)
  (cond ((null ways) 'no-more)
        (t (show-one names (car ways)) (show names (cdr ways)))))

(define (ask goals)
  (let ((ways (prove-all goals nil)) (names (unknowns goals nil)))
    (cond ((null ways) 'no)
          ((null names) 'yes)
          (t (show names ways)))))
(define (add rule) (setq rules (append rules (list rule))) (car rule))

; What comes after <- and ?- is a thing to look at and not to work out, so they are macros.
(define <- (macro rule (list 'add (list 'quote rule))))
(define ?- (macro goals (list 'ask (list 'quote goals))))

; ---- Something to begin with
(<- (made-of-chips vmh11))
(<- (made-of-chips calculator))
(<- (likes ada puns))
(<- (likes ada 'x) (made-of-chips 'x))
(<- (parent tom ann))
(<- (parent ann ada))
(<- (parent ann bob))
(<- (grandparent 'x 'z) (parent 'x 'y) (parent 'y 'z))
(<- (join () 'l 'l))
(<- (join ('x . 'a) 'b ('x . 'c)) (join 'a 'b 'c))
