; HANOI.LSP: the Towers of Hanoi.
;
; (hanoi 3) says how to move three discs from peg a to peg c, one at a time, never putting
; a disc on a smaller one. It shows a function that calls itself twice: to move n discs,
; move n - 1 out of the way, move the biggest, and move the n - 1 back on top of it.
;
; (moves 10) only counts the moves, for timing: 1023.

(define (hanoi n) (move n 'a 'c 'b))

(define (move n from to spare)
  (cond ((= n 0) 'done)
        (t (move (- n 1) from spare to)
           (princ "Move disc ")
           (princ n)
           (princ " from ")
           (princ from)
           (princ " to ")
           (princ to)
           (terpri)
           (move (- n 1) spare to from))))

(define (moves n)
  (if (= n 0)
      0
      (+ 1 (+ (moves (- n 1)) (moves (- n 1))))))
