; ANIMAL.LSP: think of an animal, and it guesses which. When it is wrong it learns yours.
;
; (animal) starts it. Answer yes or no. When it asks for a question, write it in brackets:
; (does it have stripes). (save "zoo") keeps what it has learned, and (load "zoo") has it back.
;
; An old game: it was in David Ahl's BASIC Computer Games of 1978. In BASIC the questions are
; strings with numbers in them. Here all that it knows is one list, and (pp knows) shows it.

; What it knows is either an animal, or a question and what to think if the answer is yes, and
; if it is no: (question yes no).
(define knows
  '((does it live in water)
    ((does it have fins) goldfish frog)
    ((does it fly) sparrow
     ((is it bigger than a man) elephant cat))))

(define (say words)
  (cond ((atom words) (princ words))
        ((null (cdr words)) (princ (car words)))
        (t (princ (car words)) (princ " ") (say (cdr words)))))

(define (yes)
  (princ "? ")
  (let ((a (read)))
    (cond ((member a '(yes y)) t)
          ((member a '(no n)) nil)
          (t (princ "yes or no") (yes)))))

; Go down the list by the answers, and come back up with the list as it is afterwards.
(define (walk it)
  (cond ((atom it) (guess it))
        (t (say (car it))
           (if (yes)
               (list (car it) (walk (cadr it)) (caddr it))
               (list (car it) (cadr it) (walk (caddr it)))))))

(define (guess animal)
  (say (list "Is it a" animal))
  (cond ((yes) (say '("I knew it!")) (terpri) animal)
        (t (learn animal))))

; The new question takes the place of the animal that was wrong.
(define (learn wrong)
  (princ "I give up. What is it? ")
  (let ((new (read)))
    (say (list "A question that is yes for a" new "and no for a" wrong))
    (terpri)
    (princ "in brackets: ")
    (let ((question (read)))
      (if (atom question)
          (progn (princ "That was not in brackets, so I did not learn it.") (terpri) wrong)
          (progn (say '("Thank you. I will remember.")) (terpri) (list question new wrong))))))

(define (animal)
  (say '("Think of an animal."))
  (terpri)
  (setq knows (walk knows))
  (princ "Another")
  (if (yes) (animal) 'bye))
