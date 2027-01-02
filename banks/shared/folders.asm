; ============================================================
;  The folders of the card, one for each kind of file. A folder has room for 255 files, and is laid out as docs/sd-card.md says.
;  Where it starts on the card is the high byte of the sector's number: sector f x 65,536. That byte goes in C2, and stays there.
;  tools/card.py and simulator/machine.js have the same list.
; ============================================================
F_B8S   = $00           ; B8Script's programs. This one is at the start of the card
F_BAS   = $10           ; BASIC's
F_LSP   = $11           ; Lisp's
F_FTH   = $12           ; Forth's, and whatever files its programs make
F_PL    = $13           ; Prolog's
F_Z     = $14           ; Zork's stories and saved games
F_CH8   = $15           ; CHIP-8's games
F_PTP   = $16           ; the KIM-1's paper tapes
F_A1    = $17           ; the Apple 1's
F_TXT   = $18           ; everything else
F_P     = $19           ; the ZX81's: its programs, and its ROM
F_ST    = $1A           ; Smalltalk's: its programs, its library, and its memory as it was saved
F_C     = $1B           ; C's: programs for the RISC-V, and their sources
F_PET   = $1C           ; the PET's: its programs, and what makes the 6502 one
F_ELF   = $1D           ; the 1802's: programs for the COSMAC ELF, and games for the Studio II
