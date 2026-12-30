; DERIV.LSP: the derivative of a formula.
;
; (deriv '(* x x) 'x) is (* 2 x). It shows that a program and a formula are the same kind
; of thing here: a list. A formula is a number, a name, (+ a b) or (* a b).
;
; Try (deriv '(+ (* 3 (* x x)) (* 5 x)) 'x).  It comes to (+ (* 6 x) 5).

(define (deriv e x)
  (cond ((number e) 0)
        ((atom e) (if (eq e x) 1 0))
        ((eq (car e) '+)
         (sum (deriv (cadr e) x) (deriv (caddr e) x)))
        ((eq (car e) '*)
         (sum (product (cadr e) (deriv (caddr e) x))
              (product (deriv (cadr e) x) (caddr e))))
        (t (list 'deriv e x))))

; sum and product make (+ a b) and (* a b), and tidy as they go: 0 + a is a, 1 * a is a,
; a + a is 2 * a, and two numbers are worked out.
(define (sum a b)
  (cond ((and (number a) (number b)) (+ a b))
        ((eq a 0) b)
        ((eq b 0) a)
        ((equal a b) (product 2 a))
        (t (list '+ a b))))

(define (product a b)
  (cond ((and (number a) (number b)) (* a b))
        ((eq a 0) 0)
        ((eq b 0) 0)
        ((eq a 1) b)
        ((eq b 1) a)
        ((number b) (product b a))
        ((and (number a) (and (not (atom b)) (and (eq (car b) '*) (number (cadr b)))))
         (product (* a (cadr b)) (caddr b)))
        (t (list '* a b))))
