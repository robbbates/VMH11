; QUEENS.LSP: eight queens on a chessboard, none attacking another.
;
; (queens 8) finds a way and draws it. (queens 6) is quicker. It shows searching by trying
; and going back: put a queen in a row, try to place the rest, and if that fails move her on.
;
; A board is the list of the queens' columns, the newest row first: (4 2) is a queen in
; column 4 of the newest row and one in column 2 of the row before it.

(define (queens n)
  (draw (place n n nil) n))

; Place k more queens on a board of n columns. The answer is the full board, or nil.
(define (place k n board)
  (if (= k 0)
      board
      (try 1 k n board)))

; Try each column for the next row, from col on.
(define (try col k n board)
  (cond ((> col n) nil)
        ((and (safe col board 1) (place (- k 1) n (cons col board))))
        (t (try (+ col 1) k n board))))

; Can a queen stand in column col? away says how many rows back the first queen of board is.
(define (safe col board away)
  (cond ((null board) t)
        ((= (car board) col) nil)
        ((= (car board) (+ col away)) nil)
        ((= (car board) (- col away)) nil)
        (t (safe col (cdr board) (+ away 1)))))

(define (draw board n)
  (cond ((null board) 'none)
        (t (mapcar (lambda (col) (row 1 col n)) board)
           board)))

(define (row i col n)
  (cond ((> i n) (terpri))
        (t (princ (if (= i col) " Q" " ."))
           (row (+ i 1) col n))))
