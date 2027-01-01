(defun len (x) (cond ((null (cdr x)) (sub 1 1)) (t (add 1 (len (cdr x))))))
(defun sum (x) (cond ((null (cdr x)) (sub 1 1)) (t (add (car x) (sum (cdr x))))))
(defun last (x) (cond ((null (cdr (cdr x))) (car x)) (t (last (cdr x)))))
(defun app (x y) (cond ((null (cdr x)) y) (t (cons (car x) (app (cdr x) y)))))
