; TZFM (G1-Mods type 116): a through-zero FM oscillator, a sine.
;   inputs 0 Master, 1 CV, 2 FM        output 0 Out
;   parameters 0 Pitch, 1 Fine, 2 Index, 3 CV amt, 4 Feedback
; Audio rate. A slave oscillator: Master brings the master's increment (a MasterOsc, or the
; note's own when nothing is plugged in), Pitch and Fine are a ratio to it (their routines send
; 2^((v - 64) / 12) as 8.16 and 2^((v - 64) / 1200) / 2, so the code only multiplies). FM is
; linear and goes through zero: the increment is inc (1 + 32 m), m = FM * (Index + CV amt * CV
; * 4) / 2, so it turns negative and the phase runs backwards. The phase is the whole word (one
; cycle, wrapping by itself). Feedback adds a quarter of the last output to the phase, a sine
; towards a saw. The sine is the parabola 4 p (1 - |p|), corrected by 0.225 (s |s| - s).
; X data (10 words): [0] Pitch's ratio, [1] Fine's, [2] Index, [3] CV amt, [4] Feedback
; (fractions; all written by their routines), [5] the phase, [6] the last output, at full
; scale, [7] 1 ($7FFFFF), [8] 0.225, [9] 10.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it.

    move x:$0,x0            ; @in0  x0 = the master's increment
    move x:(r3),y0          ;       Pitch's ratio
    mpy y0,x0,a
    asl #$6,a,a
    move a,x0
    move x:(r3+$1),y0       ;       Fine's, halved
    mpy y0,x0,a
    asl a
    move a,x1               ;       x1 = inc
; --- m = FM * (Index + CV amt * CV * 4) / 2
    move x:$0,y1            ; @in1  y1 = CV
    move y1,b
    asl #$2,b,b
    tst b
    clr b iflt              ;       below 0: 0
    move b,y1
    move x:(r3+$3),x0       ;       CV amt
    mpy x0,y1,a
    move x:(r3+$2),b        ;       Index
    add a,b
    asr b
    move b,x0
    move x:$0,y0            ; @in2  y0 = FM
    mpy y0,x0,a             ;       m
    move a,y0
    mpy x1,y0,a             ;       inc m
    asl #$5,a,a
    add x1,a                ;       inc (1 + 32 m): through zero
; --- the phase, wrapping in a1
    move x:(r3+$5),b
    add b,a
    move a1,x:(r3+$5)
    move a1,b
; --- feedback: p = the phase + the last output / 4 * Feedback
    move x:(r3+$4),x1
    move x:(r3+$6),y1
    mpy y1,x1,a
    asr a
    asr a
    add b,a
    move a1,x0              ;       x0 = p, -1..1 one cycle
; --- the sine: s = 4 p (1 - |p|), s += 0.225 (s |s| - s)
    move x0,a
    abs a
    move x:(r3+$7),b
    sub a,b                 ;       1 - |p|
    move b,y0
    mpy y0,x0,a
    asl #$2,a,a             ;       s
    move a,x0
    abs a
    move a,y0
    mpy y0,x0,a             ;       s |s|
    move x0,b
    sub b,a
    move a,x1
    move x:(r3+$8),y1       ;       0.225
    mpy y1,x1,a
    add x0,a
    move a,x:(r3+$6)        ;       the last output, at full scale
    asr #$2,a,a             ;       an oscillator's level: a quarter of the word
    tfr a,b
    move r3,a
    move x:(r3+$9),x0
    add x0,a
    move a1,r3              ;       r3 -> past the data
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
