\ KEYS.FTH: names for the other keys that EKEY gives. K-UP, K-DOWN, K-LEFT and K-RIGHT are in the ROM
\
\ A key like these comes as Esc, [ and a letter or a digit. EKEY makes 256 + that of it.
\ Picocom, PuTTY and the page send these. F1 to F12 differ from terminal to terminal

328 CONSTANT K-HOME     326 CONSTANT K-END
309 CONSTANT K-PRIOR    310 CONSTANT K-NEXT     \ page up and page down
306 CONSTANT K-INSERT   307 CONSTANT K-DELETE
