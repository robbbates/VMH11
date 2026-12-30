; EVAL.LSP: Lisp, written in Lisp.
;
; (ev e vars) works out the expression e, as the ROM itself would. It knows five things:
; a number or a name, quote, if, lambda and define, and calling a function. That is all
; there is to a Lisp: the rest of this file is how to pair names with values.
;
; Try it:  (lisp)  and then, at its own prompt:
;     (define fact (lambda (n) (if (= n 0) 1 (* n (fact (- n 1))))))
;     (fact 5)
; fact is run by ev, which is run by the ROM. Ctrl-C leaves.

; The variables are a list of pairs, each a name and its value: ((n . 5) (x . a)).
; globals is such a list too, for the names that define makes. It starts with the
; functions that ev does not work out for itself but hands to the ROM.
(define (primitive name) (cons name (list 'primitive (eval name))))
(define globals (mapcar primitive '(car cdr cons eq atom null + - * < =)))

(define (lookup name vars)
  (let ((here (assoc name vars)))
    (if here
        (cdr here)
        (cdr (assoc name globals)))))

; The heart of it. Each line is one kind of expression.
(define (ev e vars)
  (cond ((number e) e)
        ((null e) nil)
        ((eq e 't) t)
        ((atom e) (lookup e vars))
        ((eq (car e) 'quote) (cadr e))
        ((eq (car e) 'if)
         (if (ev (cadr e) vars)
             (ev (caddr e) vars)
             (ev (cadddr e) vars)))
        ((eq (car e) 'lambda)
         (list 'closure (cadr e) (caddr e) vars))
        ((eq (car e) 'define)
         (setq globals (cons (cons (cadr e) (ev (caddr e) vars)) globals))
         (cadr e))
        (t (call (ev (car e) vars) (evlist (cdr e) vars)))))

; A function's arguments are worked out one by one, into a list.
(define (evlist l vars)
  (if (null l)
      nil
      (cons (ev (car l) vars) (evlist (cdr l) vars))))

; A function is (primitive f), or (closure parameters body variables): what lambda made,
; with the variables that were there when it was made. To call one, its body is worked out
; with its parameters paired with the arguments, in front of those variables.
(define (call f args)
  (if (eq (car f) 'primitive)
      (apply (cadr f) args)
      (ev (caddr f) (pair (cadr f) args (cadddr f)))))

(define (pair names values vars)
  (if (null names)
      vars
      (cons (cons (car names) (car values))
            (pair (cdr names) (cdr values) vars))))

(define (cadddr x) (car (cdr (cddr x))))

; Its own prompt: read, ev, print, for ever.
(define (lisp)
  (princ "lisp> ")
  (print (ev (read) nil))
  (lisp))
