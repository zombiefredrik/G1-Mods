; Fold (G1-Mods type 119): a wavefolder, Serge-style.
;   inputs 0 CV, 1 In        output 0 Out
;   parameters 0 Fold, 1 Symm, 2 CV amt, 3 Out
; Audio rate. In is driven by 1 + 15 f, where f = Fold + CV amt * CV * 4, held to 0..1 (a
; control signal below 0 counts as 0); Symm / 2 is added, for even harmonics; the result is
; folded once into -1..1 (tri(y) = 2 |((y + 1) / 2) mod 2| - 1, the wrap done by taking the
; accumulator's low 24 bits), its tips rounded (1.5 y - 0.5 y^3), and a one-pole DC blocker
; (about 30 Hz) takes out what Symm adds.
; X data (10 words): [0] Fold, [1] Symm, [2] CV amt, [3] Out (fractions, written by their
; routines), [4] the DC blocker's state, [5] 1 ($7FFFFF), [6] 1/3, [7] the DC blocker's factor,
; [8] 10, [9] the folded sample, kept for the DC blocker.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it.

    move x:$0,y1            ; @in0  y1 = CV
    move y1,b
    asl #$2,b,b             ;       CV * 4
    tst b
    clr b iflt              ;       below 0: 0
    move b,y1
    move x:(r3+$2),x1       ;       x1 = CV amt
    mpy y1,x1,a
    move x:(r3),b           ;       b = Fold
    add a,b
    move x:(r3+$5),x1       ;       x1 = 1
    cmp x1,b
    ble fok
    move x1,b               ;       f at most 1
fok:
    move b,y1               ;       y1 = f
    move x:$0,x0            ; @in1  x0 = In
    mpy x0,y1,a             ;       f x
    tfr a,b
    asl #$4,a,a             ;       16 f x
    sub b,a                 ;       15 f x
    add x0,a                ;       x (1 + 15 f)
    move x:(r3+$1),b        ;       Symm
    asr b
    add b,a                 ;       y
; --- the fold, one wrap
    add x1,a                ;       y + 1
    asr a                   ;       / 2
    move a1,x0              ;       mod 2
    move x0,a
    abs a
    asl a
    sub x1,a                ;       2 |u| - 1
; --- the tips rounded: 1.5 y - 0.5 y^3
    move a,x0
    mpy x0,x0,b
    move b,y0
    mpy y0,x0,b             ;       y^3
    move b,x1
    move x:(r3+$6),y1       ;       1/3
    mpy y1,x1,b
    sub b,a                 ;       y - y^3 / 3
    tfr a,b
    asr b
    add b,a                 ;       * 1.5
; --- the DC blocker: s += (y - s) k, out = y - s
    move x:(r3+$4),b        ;       s
    move a,x:(r3+$9)        ;       y
    sub b,a
    move a,x0
    move x:(r3+$7),y1       ;       k
    mpy x0,y1,a
    add b,a                 ;       the new s
    move x:(r3+$9),b
    move a,x:(r3+$4)
    sub a,b                 ;       y - s
; --- the level
    move b,x0
    move x:(r3+$3),y1       ;       Out
    mpy x0,y1,b
    move r3,a
    move x:(r3+$8),x0
    add x0,a
    move a1,r3              ;       r3 -> past the data
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
