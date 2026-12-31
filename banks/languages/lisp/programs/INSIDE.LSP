; INSIDE.LSP: a small adventure. You are inside a VMH11, and it has stopped.
;
; (inside) starts it. Say what you do in one or two words, and Enter: north, take crystal,
; look, have, drop lamp. quit ends it. Two things are missing: find them, and put them where
; they belong.
;
; The places are the chips, and they lie as they do in the block diagram: ROM, PC, SEQ and
; CTL along the north side of the bus, and RAM, MAR, UART and ALU along the south.

; ---- The places: a name, the lines that say what you see, and the ways out
(define places
  '((bus1
     ("The west end of the bus, a road with eight lanes. Not a byte in sight. The"
      "ROM is north and the RAM is south. The road goes east.")
     (north . rom) (south . ram) (east . bus2))
    (bus2
     ("The bus. A sign says NO STOPPING, and everything has stopped. PC is north,"
      "and MAR is south.")
     (north . pc) (south . mar) (west . bus1) (east . bus3))
    (bus3
     ("The bus. Tire marks of a very fast byte. SEQ is north, the UART south.")
     (north . seq) (south . uart) (west . bus2) (east . bus4))
    (bus4
     ("The east end of the bus. CTL is north, and the ALU is south.")
     (north . ctl) (south . alu) (west . bus3))
    (rom
     ("The ROM: 32 libraries, one behind the other, and only one is open. Every"
      "book is chained to its shelf. You can read here, and never write.")
     (south . bus1))
    (pc
     ("The program counter. Fourteen flip-flops sit in a row like owls, and wait"
      "for a clock that does not tick. Under one of them something glitters.")
     (south . bus2))
    (seq
     ("The sequencer: a great wheel with 53 steps on its rim, and it stands still."
      "In its middle is a hole, where a crystal belongs.")
     (south . bus3))
    (ctl
     ("Control: nine levers, and a clerk who looks up. 'Have we met?' he asks. He"
      "asks it again. He remembers nothing.")
     (south . bus4))
    (ram
     ("The RAM, a city of 65,536 little houses. In one of them a small thing hums.")
     (north . bus1))
    (mar
     ("The address register: sixteen big digits on a wall. They show the last place"
      "that somebody looked at, and it is in the RAM.")
     (north . bus2))
    (uart
     ("The UART, a harbor. Letters come in on a rope, one bit at a time. Far out"
      "you see the lights of a terminal.")
     (north . bus3))
    (alu
     ("The ALU, a workshop with half a calculator on the bench. A little drawer"
      "says CARRY, and it is empty.")
     (north . bus4))))

; ---- The things: what each looks like, and where it is. What you carry is at the place me
(define looks
  '((lamp . "a lamp. It is an LED, and a cheerful red")
    (crystal . "a crystal, which would like to tick 7,372,800 times a second")
    (carry . "the carry, a single bit that ran away from home")))
(define where nil)
(define here nil)

(define (move thing place)
  (rplacd (assoc thing where) place))
(define (at-place thing) (cdr (assoc thing where)))
(define (have thing) (eq (at-place thing) 'me))

; Print a line, or a list of lines.
(define (tell x)
  (cond ((null x) nil)
        ((atom x) (princ x) (terpri))
        (t (tell (car x)) (tell (cdr x)))))

(define (show-things all place)
  (cond ((null all) nil)
        ((eq (cdr (car all)) place)
         (princ "  ") (princ (car (car all))) (princ ": ")
         (tell (cdr (assoc (car (car all)) looks)))
         (show-things (cdr all) place))
        (t (show-things (cdr all) place))))

; The RAM is dark. Without the lamp you see nothing in it, and can take nothing.
(define (dark) (and (eq here 'ram) (not (have 'lamp))))

(define (look)
  (terpri)
  (cond ((dark) (tell "It is dark in the RAM. Something hums. You feel your way back: north."))
        (t (tell (cadr (assoc here places)))
           (show-things where here))))

(define (go way)
  (let ((door (assoc way (cddr (assoc here places)))))
    (cond (door (setq here (cdr door)) (look))
          (t (tell "There is no way there.")))))

(define (take thing)
  (cond ((have thing) (tell "You have it already."))
        ((or (dark) (not (eq (at-place thing) here))) (tell "You do not see that here."))
        (t (move thing 'me) (tell "Taken."))))

; To drop a thing where it belongs is to mend the machine.
(define (drop thing)
  (cond ((not (have thing)) (tell "You do not have that."))
        (t (move thing here)
           (cond ((and (eq thing 'crystal) (eq here 'seq))
                  (tell "The crystal jumps into the hole. TICK. The wheel shivers."))
                 ((and (eq thing 'carry) (eq here 'alu))
                  (tell "The carry crawls into its drawer. Somewhere 255 and 1 make 256 again."))
                 (t (tell "Dropped."))))))

(define (mended)
  (and (eq (at-place 'crystal) 'seq) (eq (at-place 'carry) 'alu)))

(define (help)
  (tell '("north, south, east, west, look, have, quit. And take or drop with a thing:"
          "take lamp.")))

; One command. take and drop want a second word, and read waits for it. It comes to nil when
; the game is to end.
(define (obey word)
  (cond ((member word '(north south east west)) (go word) t)
        ((member word '(n s e w))
         (go (cdr (assoc word '((n . north) (s . south) (e . east) (w . west))))) t)
        ((eq word 'go) t)
        ((member word '(look l)) (look) t)
        ((eq word 'take) (take (read)) t)
        ((member word '(drop put)) (drop (read)) t)
        ((member word '(have i))
         (tell "You have:") (show-things where 'me) t)
        ((eq word 'quit) nil)
        (t (help) t)))

(define (play)
  (cond ((mended)
         (terpri)
         (tell '("The wheel turns. The owls count. Bytes rush by on all eight lanes, and far"
          "out in the harbor the terminal says:"))
         (tell "VMH11 Lisp")
         'the-end)
        (t (princ "* ") (if (obey (read)) (play) 'bye))))

(define (inside)
  (setq here 'bus2)
  (setq where (list (cons 'lamp 'uart) (cons 'crystal 'pc) (cons 'carry 'ram)))
  (cls)
  (tell '("You were only going to look at the chips. Now you are among them, and tiny."
          "It is quiet. A machine that runs seven million steps a second never is."))
  (look)
  (play))
