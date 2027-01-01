; ============================================================
;  The letters. In the copy of the screen each is one byte: its code in CP437, the set of letters that the PC of 1981 had in its video card. Nearly all BBSs use it, for its lines and
;  blocks. A Linux machine sends UTF-8, and each letter of CP437 has a number in Unicode too. So these tables go both ways:
;
;       UHI, ULO        by the code: its number in Unicode, upper and lower half
;       AP              by the code: what is most like it in plain ASCII
;       I00, I25        by the lower half of a number from $00A0 or from $2500 up: the code. They are made out of the first two, when the power comes on
;
;  Codes 32 to 126 are ASCII everywhere, so they need no table. In AP that place is used for the VT100's own set with the lines: its letters _ to ~ as codes.
; ============================================================
        AT   UHI                ; 0 to 31: cards, arrows, a smile
        BYTES $00,$26,$26,$26,$26,$26,$26,$20,$25,$25,$25,$26,$26,$26,$26,$26
        BYTES $25,$25,$21,$20,$00,$00,$25,$21,$21,$21,$21,$21,$22,$21,$25,$25
        AT   UHI+127
        BYTES $23,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
        BYTES $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$20
        BYTES $01,$00,$00,$00,$00,$00,$00,$00,$00,$00,$23,$00,$00,$00,$00,$00
        BYTES $00,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25
        BYTES $25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25
        BYTES $25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25,$25
        BYTES $25,$03,$00,$03,$03,$03,$03,$00,$03,$03,$03,$03,$03,$22,$03,$03
        BYTES $22,$22,$00,$22,$22,$23,$23,$00,$22,$00,$22,$00,$22,$20,$00,$25
        BYTES $00
        AT   ULO
        BYTES $20,$3A,$3B,$65,$66,$63,$60,$22,$D8,$CB,$D9,$42,$40,$6A,$6B,$3C
        BYTES $BA,$C4,$95,$3C,$B6,$A7,$AC,$A8,$91,$93,$92,$90,$1F,$94,$B2,$BC
        AT   ULO+127
        BYTES $02,$C7,$FC,$E9,$E2,$E4,$E0,$E5,$E7,$EA,$EB,$E8,$EF,$EE,$EC,$C4
        BYTES $C5,$C9,$E6,$C6,$F4,$F6,$F2,$FB,$F9,$FF,$D6,$DC,$A2,$A3,$A5,$A7
        BYTES $92,$E1,$ED,$F3,$FA,$F1,$D1,$AA,$BA,$BF,$10,$AC,$BD,$BC,$A1,$AB
        BYTES $BB,$91,$92,$93,$02,$24,$61,$62,$56,$55,$63,$51,$57,$5D,$5C,$5B
        BYTES $10,$14,$34,$2C,$1C,$00,$3C,$5E,$5F,$5A,$54,$69,$66,$60,$50,$6C
        BYTES $67,$68,$64,$65,$59,$58,$52,$53,$6B,$6A,$18,$0C,$88,$84,$8C,$90
        BYTES $80,$B1,$DF,$93,$C0,$A3,$C3,$B5,$C4,$A6,$98,$A9,$B4,$1E,$C6,$B5
        BYTES $29,$61,$B1,$65,$64,$20,$21,$F7,$48,$B0,$19,$B7,$1A,$7F,$B2,$A0
        BYTES $A0
        AT   AP
        TEXT " @@vo+^.#o#mf&&*"
        TEXT "><|!PS-|^v><L-^v"
        AT   AP+$5F             ; what ESC ( 0 makes of the letters from _ to ~
        BYTES $20,$04,$B1,$3F,$3F,$3F,$3F,$F8,$F1,$3F,$3F,$D9,$BF,$DA,$C0,$C5
        BYTES $C4,$C4,$C4,$C4,$C4,$C3,$B4,$C1,$C2,$B3,$F3,$F2,$E3,$3D,$9C,$FA
        TEXT "^CueaaaaceeeiiiA"
        TEXT "AEaAooouuyOUcLYP"
        TEXT "faiounNao?--??!<"
        TEXT ">###|+++++|+++++"
        TEXT "+++++-++++++++-+"
        TEXT "++++++++++++####"
        TEXT "#abGpEsutFTOd8fe"
        TEXT "n=+><()/~o..vn2#"
        TEXT " "
; ---- I00: first what is most like those letters that CP437 does not have
        AT   I00
        LDA #$A0                ; (below $A0 are codes that nobody uses)
LETTE1: STI #'?'
        SUB #1
        JNZ LETTE1
        BYTES $FF,$3F,$3F,$3F,$6F,$3F,$7C,$3F,$22,$63,$3F,$3F,$3F,$2D,$72,$2D
        BYTES $3F,$3F,$3F,$33,$27,$3F,$3F,$3F,$2C,$31,$3F,$3F,$3F,$3F,$3F,$3F
        BYTES $41,$41,$41,$41,$3F,$3F,$3F,$3F,$45,$3F,$45,$45,$49,$49,$49,$49
        BYTES $44,$3F,$4F,$4F,$4F,$4F,$3F,$78,$4F,$55,$55,$55,$3F,$59,$50,$3F
        BYTES $3F,$3F,$3F,$61,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F,$3F
        BYTES $64,$3F,$3F,$3F,$3F,$6F,$3F,$3F,$ED,$3F,$3F,$3F,$3F,$79,$70,$3F
; ---- I25: lines up to $7F, and ours that is most like all the many that it does not have is the cross. Then blocks, and then other figures
        LML #0,#>I25
        LDA #$80
LETTE2: STI #$C5
        SUB #1
        JNZ LETTE2
        LDA #$80
LETTE3: STI #$FE
        SUB #1
        JNZ LETTE3
        AT   I25+$01
        BYTES $C4,$B3,$B3,$C4,$C4,$B3,$B3,$C4,$C4,$B3,$B3
        AT   I25+$0F
        BYTES $DA
        AT   I25+$13
        BYTES $BF
        AT   I25+$17
        BYTES $C0
        AT   I25+$1B
        BYTES $D9
        AT   I25+$23
        BYTES $C3
        AT   I25+$2B
        BYTES $B4
        AT   I25+$33
        BYTES $C2
        AT   I25+$3B
        BYTES $C1
        AT   I25+$6D
        BYTES $DA,$BF,$D9,$C0
; ---- and then those that it has: each code is put down in the place of its number
        STC CH,#128             ; (128 to 255, and then 0 to 31)
LETTE4: LML CH,#>ULO
        LDA M+
        STA T
        LML CH,#>UHI
        LDA M+
        JZ  LETTE5
        XOR #$25
        JNZ LETTE6
        LDA CH
        LML T,#>I25
        STA M+
        JMP LETTE6
LETTE5: LDA CH
        LML T,#>I00
        STA M+
LETTE6: INC CH
        XOR #32
        JNZ LETTE4
