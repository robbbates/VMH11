; ============================================================
;  The line "how this works" once more, on the screen's last row: for a computer that cleans the screen itself when it starts, and the
;  line with it. INCLUDE it behind start-disk.asm. UCSD Pascal and the KIM-1 take it in.
;
;       CALL STLOW      where the computer waits for its first key, or has cleaned the screen. It does nothing if there is no text, or if a
;                       key has come already
;       CALL STLOWX     where a key has come, before STFIRST: that row is made empty again. A is not kept
;
;  While the line stands there, SDFLD is 2. ESC 7 keeps the cursor's place, and ESC 8 puts it back: the computer knows nothing of this.
;  What the ROM must give: STROW, 40 bytes in one page that nobody needs at those two times
; ============================================================
        LOOSE
STLOW:  LDA SDFLD
        XOR #F_TXT
        JNZ STLOW9
        STC SDFLD,#2
        AT  STROW
        BYTES 27,'7',27
        TEXT "[24;1HEsc: how this works"
        BYTES 27,'8',0
        CALL STLOWS
STLOW9: RET STLOW
        LOOSE
STLOWX: LDA SDFLD
        XOR #2
        JNZ STLOWX9
        AT  STROW
        BYTES 27,'7',27
        TEXT "[24;1H"
        BYTES 27,'[','K',27,'8',0
        CALL STLOWS
STLOWX9:
        RET STLOWX
; ---- send what is at STROW, up to a 0
        LOOSE
STLOWS: STC SDT,#<STROW
STLOWS1:
        LML SDT,#>STROW
        LDA M+
        JZ  STLOWS2
        CALL STOUT
        INC SDT
        JMP STLOWS1
STLOWS2:
        RET STLOWS
