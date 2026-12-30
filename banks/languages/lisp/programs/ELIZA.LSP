; ELIZA.LSP: a program that talks back, after Joseph Weizenbaum's ELIZA of 1966.
;
; (eliza) starts it. Say things as a list of words, in brackets, with no commas and no
; full stops:  (i am tired of this)   and  (bye)  to stop.
;
; It shows what Lisp was first known for: a sentence is a list of words, and a program
; can look through such a list, take a piece out of it and build a new one.

; The rules, tried in this order. Each is some words to look for, and an answer. A * in
; the answer stands for whatever was said after those words, turned round: "my" becomes
; "your", "i" becomes "you".
(define rules
  '(((i am) (why are you *))
    ((i feel) (do you often feel *))
    ((i want) (what would it mean to you to have *))
    ((i think) (do you really think *))
    ((i can not) (what makes you think you can not *))
    ((you are) (what makes you think i am *))
    ((because) (is that the real reason))
    ((my) (tell me more about your *))
    ((mother) (tell me about your family))
    ((father) (tell me about your family))
    ((dream) (what does that dream suggest to you))
    ((computer) (do machines worry you))
    ((sorry) (there is no need to be sorry))
    ((yes) (you seem quite sure))
    ((no) (why not))
    ((you) (we were talking about you and not about me))
    ((hello) (hello. what is on your mind))))

; What to say when no rule fits.
(define others
  '((please go on) (what does that suggest to you) (i see) (tell me more)))

(define swaps
  '((i . you) (me . you) (my . your) (am . are) (you . i) (your . my) (are . am)))

; If the sentence s starts with the words of key: what follows them, in a list of one
; thing. If not: nil. (The list of one tells "nothing follows" from "it does not start so".)
(define (starts key s)
  (cond ((null key) (list s))
        ((null s) nil)
        ((eq (car key) (car s)) (starts (cdr key) (cdr s)))
        (t nil)))

; The same, wherever in s the words of key stand.
(define (after key s)
  (cond ((null s) nil)
        ((starts key s))
        (t (after key (cdr s)))))

; A copy of the answer, with rest in place of each *.
(define (fill words rest)
  (cond ((null words) nil)
        ((eq (car words) '*) (append rest (fill (cdr words) rest)))
        (t (cons (car words) (fill (cdr words) rest)))))

(define (turn s)
  (mapcar (lambda (word)
            (let ((swap (assoc word swaps)))
              (if swap (cdr swap) word)))
          s))

(define (nth n l) (if (= n 0) (car l) (nth (- n 1) (cdr l))))

(define (answer s rules)
  (if (null rules)
      (nth (random (length others)) others)
      (let ((rest (after (car (car rules)) s)))
        (if rest
            (fill (cadr (car rules)) (turn (car rest)))
            (answer s (cdr rules))))))

(define (say words)
  (cond ((null words) (terpri))
        (t (princ (car words))
           (princ " ")
           (say (cdr words)))))

; talk ends by calling itself, so it can go on for as long as you like.
(define (talk)
  (let ((s (read)))
    (cond ((atom s) (say '(please say it in brackets)) (talk))
          ((equal s '(bye)) (say '(goodbye)))
          (t (say (answer s rules)) (talk)))))

(define (eliza)
  (say '(tell me what is on your mind))
  (talk))
