; CHASE.LSP: a small game. You are @. Pick up all five * before the monster M reaches you.
;
; (chase) starts it. w is up, s is down, a is left, d is right, and q gives up.
; No Enter is needed.
;
; It shows key, which gives a key without waiting, at and cls, which move the cursor and
; clear the screen, and random.

(define width 30)
(define height 12)

(define (put row col what) (at row col) (princ what))

; Wait for a key, and give its number: w is 119.
(define (wait)
  (let ((k (key)))
    (if k k (wait))))

(define (limit n most)
  (cond ((< n 1) 1)
        ((> n most) most)
        (t n)))

; One step from a toward b.
(define (toward a b)
  (cond ((< a b) (+ a 1))
        ((> a b) (- a 1))
        (t a)))

(define (far a b) (if (< a b) (- b a) (- a b)))

; The stars are a list of places: each is (row . column).
(define (scatter n)
  (if (= n 0)
      nil
      (cons (cons (+ 2 (random (- height 1))) (+ 2 (random (- width 1))))
            (scatter (- n 1)))))

(define (show stars)
  (cond ((null stars) nil)
        (t (put (car (car stars)) (cdr (car stars)) "*")
           (show (cdr stars)))))

(define (without place stars)
  (cond ((null stars) nil)
        ((equal place (car stars)) (cdr stars))
        (t (cons (car stars) (without place (cdr stars))))))

; One turn. You are at row r, column c, and the monster at mr, mc.
(define (play r c mr mc stars)
  (show stars)
  (put mr mc "M")
  (put r c "@")
  (at (+ height 2) 1)
  (cond ((and (= r mr) (= c mc)) (princ "It has you.") (terpri))
        ((null stars) (princ "You have them all. Well done!") (terpri))
        (t (move (wait) r c mr mc stars))))

; You move by the key k. Then the monster takes a step toward you, two times in three,
; along the way it has furthest to go.
(define (move k r c mr mc stars)
  (put r c " ")
  (put mr mc " ")
  (let ((r (limit (+ r (cond ((= k 119) -1) ((= k 115) 1) (t 0))) height))
        (c (limit (+ c (cond ((= k 97) -1) ((= k 100) 1) (t 0))) width))
        (slow (= (random 3) 0)))
    (cond ((= k 113) 'bye)
          (slow (play r c mr mc (without (cons r c) stars)))
          ((> (far r mr) (far c mc))
           (play r c (toward mr r) mc (without (cons r c) stars)))
          (t (play r c mr (toward mc c) (without (cons r c) stars))))))

(define (chase)
  (cls)
  (play 1 1 height width (scatter 5)))
