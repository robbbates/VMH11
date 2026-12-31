; GRAMMAR.LSP: makes English sentences by chance, from a grammar.
;
; (speak 5) makes five. (tree) shows how a sentence is put together. To teach it more, change
; the grammar below: it is only a list.
;
; After Peter Norvig's sentence maker, in his book Paradigms of Artificial Intelligence
; Programming, chapter 2. Copyright (c) 2018 Peter Norvig, MIT licence: see NORVIG.TXT, which
; goes with this file. The words are ours.

; Each line is a name and what may stand for it. A list is those things one after another.
; Some choices stand here twice, and so they are taken twice as often.
(define grammar
  '((sentence (someone does) (someone does) (someone claims that sentence))
    (someone (the thing) (the thing) (the quality thing) (the thing place) name)
    (does (verb someone) (verb someone) (verb someone place) (sleeps place))
    (place (in the thing) (under the thing) (behind someone))
    (quality old small angry eight-bit happy (very quality))
    (name ada zork eliza)
    (thing computer dragon monkey chip bus cat counter banana)
    (claims says hopes believes)
    (verb repairs eats follows admires programs forgets)))

(define (nth n l) (if (= n 0) (car l) (nth (- n 1) (cdr l))))
(define (any-of l) (nth (random (length l)) l))

; What a phrase becomes: a list of words. A list is made thing by thing. A name in the
; grammar becomes one of its choices, and what that becomes. Anything else is a word.
(define (make phrase)
  (cond ((null phrase) nil)
        ((not (atom phrase)) (append (make (car phrase)) (make (cdr phrase))))
        ((assoc phrase grammar) (make (any-of (cdr (assoc phrase grammar)))))
        (t (list phrase))))

(define (say words)
  (cond ((null words) (terpri))
        (t (princ (car words)) (princ " ") (say (cdr words)))))

(define (speak n)
  (cond ((= n 0) 'done)
        (t (say (make 'sentence)) (speak (- n 1)))))

; The same, but every name that was used stays in the list, in front of what it became.
(define (grow phrase)
  (cond ((null phrase) nil)
        ((not (atom phrase)) (cons (grow (car phrase)) (grow (cdr phrase))))
        ((assoc phrase grammar)
         (let ((it (any-of (cdr (assoc phrase grammar)))))
           (if (atom it) (list phrase (grow it)) (cons phrase (grow it)))))
        (t phrase)))

(define (tree) (grow 'sentence))
