; Made by tools/build_chess.py numbers, from what tools/chess_train.c has learned, and taken in by chess.asm.
V_P     = 110
V_N     = 319
V_B     = 327
V_R     = 490
V_Q     = 945
V_K     = 0
        MACRO MIDDLES
        BYTES 128,128,128,128           ; P, the files a to d, from the first rank up
        BYTES 91,103,103,80
        BYTES 104,106,101,100
        BYTES 96,98,107,116
        BYTES 107,113,112,127
        BYTES 130,119,118,147
        BYTES 127,121,122,155
        BYTES 128,128,128,128
        BYTES 104,102,119,119           ; N, the files a to d, from the first rank up
        BYTES 112,114,125,122
        BYTES 113,123,130,140
        BYTES 117,134,149,147
        BYTES 128,130,146,161
        BYTES 118,134,136,150
        BYTES 108,119,127,138
        BYTES 96,113,119,129
        BYTES 117,127,117,125           ; B, the files a to d, from the first rank up
        BYTES 126,136,125,134
        BYTES 145,123,135,131
        BYTES 130,130,142,145
        BYTES 128,136,138,142
        BYTES 131,136,138,138
        BYTES 126,127,133,132
        BYTES 125,129,125,130
        BYTES 109,120,136,137           ; R, the files a to d, from the first rank up
        BYTES 106,136,139,136
        BYTES 127,137,133,139
        BYTES 127,139,141,143
        BYTES 138,139,145,150
        BYTES 133,140,143,149
        BYTES 142,148,146,147
        BYTES 136,133,141,145
        BYTES 125,121,126,126           ; Q, the files a to d, from the first rank up
        BYTES 127,124,125,137
        BYTES 129,132,130,133
        BYTES 128,133,139,142
        BYTES 134,135,147,138
        BYTES 126,136,135,141
        BYTES 120,133,133,135
        BYTES 122,126,127,130
        BYTES 171,143,122,132           ; K, the files a to d, from the first rank up
        BYTES 145,124,121,103
        BYTES 120,112,98,84
        BYTES 99,88,77,64
        BYTES 88,78,70,60
        BYTES 88,82,44,56
        BYTES 90,81,73,62
        BYTES 89,80,70,59
        BYTES 115,128,131               ; doubled alone beside
        BYTES 128,122,105,112,131,141,151,128; passed1 passed2 passed3 passed4 passed5 passed6 passed7 passed8
        BYTES 128,131,134,137,140,142,145,148; how far my king is from my passed pawn,
        BYTES 48,45,42,39,36,33,31,28   ;   and how far the other one is
        ENDM
        MACRO ENDINGS
        BYTES 128,128,128,128           ; P, the files a to d, from the first rank up
        BYTES 131,125,137,123
        BYTES 133,134,128,125
        BYTES 141,129,122,115
        BYTES 153,149,138,125
        BYTES 159,167,163,157
        BYTES 159,174,176,173
        BYTES 128,128,128,128
        BYTES 103,108,117,126           ; N, the files a to d, from the first rank up
        BYTES 114,117,124,129
        BYTES 119,123,131,135
        BYTES 125,138,134,131
        BYTES 128,137,128,139
        BYTES 119,127,132,140
        BYTES 112,119,126,136
        BYTES 103,113,119,124
        BYTES 117,125,111,121           ; B, the files a to d, from the first rank up
        BYTES 122,121,124,118
        BYTES 131,129,126,125
        BYTES 127,128,128,131
        BYTES 126,134,129,126
        BYTES 127,126,133,127
        BYTES 125,131,130,128
        BYTES 125,128,125,129
        BYTES 124,137,128,137           ; R, the files a to d, from the first rank up
        BYTES 127,133,135,133
        BYTES 133,126,134,146
        BYTES 138,138,142,143
        BYTES 138,119,133,133
        BYTES 140,137,138,143
        BYTES 140,131,139,140
        BYTES 133,128,140,141
        BYTES 123,123,125,128           ; Q, the files a to d, from the first rank up
        BYTES 124,126,127,127
        BYTES 123,124,126,126
        BYTES 130,126,130,132
        BYTES 128,124,129,128
        BYTES 127,128,129,129
        BYTES 126,124,125,126
        BYTES 117,121,109,124
        BYTES 111,118,116,112           ; K, the files a to d, from the first rank up
        BYTES 118,110,119,133
        BYTES 125,139,138,140
        BYTES 132,136,144,138
        BYTES 130,140,160,158
        BYTES 124,139,62,136
        BYTES 114,126,149,153
        BYTES 101,114,125,135
        BYTES 116,113,119               ; doubled alone beside
        BYTES 128,120,119,146,146,151,147,128; passed1 passed2 passed3 passed4 passed5 passed6 passed7 passed8
        BYTES 128,119,109,100,91,81,72,63; how far my king is from my passed pawn,
        BYTES 48,76,104,133,161,189,217,245;   and how far the other one is
        ENDM
