; The library: what Lisp can say for itself. Power-on reads this as if it were typed.
; (pp append) shows any of it again, at the prompt.
;
; tools/lisp_strip.py takes the comments and the spaces out, and the ROM holds what is left:
; PRELUDE.MIN. So a comment or a new line here costs nothing.

; (list 1 2 3): the dot makes x all the arguments, as a list. That list is what is wanted.
(define (list . x) x)

(define (cadr x) (car (cdr x)))
(define (cddr x) (cdr (cdr x)))
(define (caddr x) (car (cddr x)))

; How long a list is. len counts as it goes, so that the last thing it does is call itself:
; a list of any length takes no more room than a short one.
(define (length l) (len l 0))
(define (len l n) (if (null l) n (len (cdr l) (+ n 1))))

; A new list: the things of a, and then b.
(define (append a b)
  (if (null a) b (cons (car a) (append (cdr a) b))))

(define (reverse l) (rev l nil))
(define (rev l r) (if (null l) r (rev (cdr l) (cons (car l) r))))

; (mapcar f l): the list of what f makes of each thing in l.
(define (mapcar f l)
  (if (null l) nil (cons (f (car l)) (mapcar f (cdr l)))))

; The same thing, or two lists whose things are equal, in the same order.
(define (equal a b)
  (cond ((eq a b) t)
        ((atom a) nil)
        ((atom b) nil)
        ((equal (car a) (car b)) (equal (cdr a) (cdr b)))))

; (member x l): the rest of l from the first x on, or nil.
(define (member x l)
  (cond ((null l) nil)
        ((equal x (car l)) l)
        (t (member x (cdr l)))))

; (assoc k l): l is a list of pairs, and this is the first whose first half is k.
(define (assoc k l)
  (cond ((null l) nil)
        ((equal k (car (car l))) (car l))
        (t (assoc k (cdr l)))))

; The screen, as a terminal understands it: Esc [ 2 J clears it, and Esc [ row ; column H
; moves the cursor. Rows and columns count from 1.
(define (esc s) (emit 27) (princ "[") (princ s))
(define (cls) (esc "2J") (esc "H"))
(define (at row col) (esc row) (princ ";") (princ col) (princ "H"))
