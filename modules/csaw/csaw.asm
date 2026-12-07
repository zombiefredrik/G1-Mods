; CSaw (G1-Mods, frame8's variant 16): the "ugly saw", after Braids' CSAW (Mutable Instruments, MIT).
;   inputs 0 Master, 1 Width CV, 2 Notch CV        output 0 Out
;   parameters 0 Pitch, 1 Fine, 2 Width, 3 Notch, 4 Level, 5 Clean
; Audio rate. A slave oscillator: Master brings the master's increment (a MasterOsc's; E4's,
; 329.6 Hz, when nothing is plugged in), Pitch and Fine are a ratio to it (their routines send
; 2^((v - 64) / 12) as 8.16 and 2^((v - 64) / 1200) / 2, so the code only multiplies).
; A sawtooth whose first samples of each period are held at a level: 3 + 60 w samples (w = Width
; + 4 * its CV, 0..1; never more than a quarter of the period), held at -s (s = Notch + 4 * its
; CV, 0..1). Then an overdrive: x = 1.5 saw + s / 4, out = 2 x (0.75 - x^2 / 4), times Level, at
; an oscillator's level (a quarter of the word).
; Clean: the two steps of each period (the wrap, +1/2 down to -s, and the notch's end, -s up to
; the saw) are rounded with a polyBLEP: within one sample of a step, at the phase distance e
; from it, the saw gets Clean K (1 - e / inc)^2, K = half the step, minus after it and plus
; before. At 0 the steps are as they are, with their aliasing.
; The phase u is the whole word, one period -1..1, wrapping by itself; the saw is u / 2.
; X data (17 words): [0] Pitch's ratio, [1] Fine's, [2] Width, [3] Notch, [4] Level, [5] Clean
; (written by their routines), [6] the phase, [7] the increment, [8] the notch's end as a phase,
; [9] s, [10] the saw, [11] and [12] the two steps' K, [13] 1 ($7FFFFF), [14] 0.5 (and a
; quarter of the period), [15] 0.75, [16] 17.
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
    move a,x:(r3+$7)
    move a,x0               ;       x0 = inc
; --- the notch's end: inc (3 + 60 w), w = Width + 4 CV in 0..1, at most a quarter of the period
    move x:$0,y1            ; @in1  y1 = Width CV
    move y1,b
    asl #$2,b,b
    tst b
    clr b iflt              ;       below 0: 0
    move x:(r3+$2),a        ;       Width
    add b,a
    move x:(r3+$d),x1       ;       1
    cmp x1,a
    tgt x1,a
    move a,y1               ;       w
    mpy x0,y1,a             ;       inc w
    move a,x1
    asl #$6,a,a             ;       64 inc w
    sub x1,a
    sub x1,a
    sub x1,a
    sub x1,a                ;       60 inc w
    add x0,a
    add x0,a
    add x0,a                ;       + 3 inc
    move x:(r3+$e),x1       ;       a quarter of the period
    cmp x1,a
    tgt x1,a
    move a,x:(r3+$8)
; --- s = Notch + 4 CV in 0..1: the held level is -s
    move x:$0,y0            ; @in2  y0 = Notch CV
    move y0,b
    asl #$2,b,b
    tst b
    clr b iflt
    move x:(r3+$3),a        ;       Notch
    add b,a
    move x:(r3+$d),x1
    cmp x1,a
    tgt x1,a
    move a,y1               ;       y1 = s
    move y1,x:(r3+$9)
    clr a
    sub y1,a
    move a,y0               ;       y0 = -s
; --- the phase; the saw u / 2, held at -s while u is before the notch's end
    move x:(r3+$6),a
    add x0,a
    move a1,x0              ;       x0 = u, wrapped
    move x0,x:(r3+$6)
    move x0,b
    asr b                   ;       the saw
    move x:(r3+$8),x1
    move x0,a
    sub x1,a
    move x:(r3+$d),x1
    add x1,a                ;       u + 1 - the notch's end: negative inside the notch
    tmi y0,b
    move b,x:(r3+$a)        ;       the saw as it is
; --- Clean: the two steps' K, then which step this sample is next to, if any
    move x:(r3+$5),a
    tst a
    beq drive
    move y1,b
    asr b
    move b,x1               ;       s / 2
    move x:(r3+$e),a
    asr a
    add x1,a                ;       the wrap's: (s + 1/2) / 2
    move a,x:(r3+$b)
    move x:(r3+$d),a
    move x:(r3+$8),b
    sub b,a
    asr a
    asr a                   ;       (1 - the end) / 4
    sub x1,a                ;       the notch's end's: (1 - the end) / 4 - s / 2
    move a,x:(r3+$c)
    move x0,y0              ;       y0 = u
    move x:(r3+$7),x0       ;       x0 = inc, the divisor
    move x:(r3+$d),x1       ;       x1 = 1
    move y0,a
    add x1,a                ;       e = u + 1: just after the wrap when below inc
    cmp x0,a
    bge before
    move x:(r3+$b),y1
    bra blep
before:
    move x1,a
    sub y0,a                ;       1 - u: just before the wrap when below inc
    cmp x0,a
    bge notch
    move x:(r3+$b),b
    neg b
    move b,y1
    bra blep
notch:
    move y0,a
    add x1,a
    move x:(r3+$8),y1
    sub y1,a                ;       e = u + 1 - the notch's end
    move x:(r3+$c),y1       ;       after it (a move leaves the flags)
    bge near
    neg a                   ;       before it
    move x:(r3+$c),b
    neg b
    move b,y1
near:
    cmp x0,a
    bge drive               ;       not within a sample of a step
blep:
    andi #$fe,ccr
    rep #<$c
    div x0,a                ;       q = e / inc, 12 bits in a0
    move a0,a
    lsl #$c,a               ;       q as a fraction
    neg a
    add x1,a                ;       1 - q
    move a,x0
    mpy x0,x0,a
    move a,x0
    mpy x0,y1,a             ;       K (1 - q)^2
    move a,x0
    move x:(r3+$5),y1
    mpy x0,y1,a             ;       times Clean
    move x:(r3+$a),b
    add a,b
    move b,x:(r3+$a)        ;       the saw, rounded
drive:
; --- the overdrive: x = 1.5 saw + s / 4, out = 2 x (0.75 - x^2 / 4)
    move x:(r3+$a),b
    move x:(r3+$9),y1       ;       s
    move b,x0
    tfr b,a
    asr a
    add x0,a                ;       1.5 saw
    tfr y1,b
    asr b
    asr b                   ;       s / 4
    add b,a
    move a,x0               ;       x, held to -1..1
    mpy x0,x0,a
    asr #$2,a,a
    move a,x1
    move x:(r3+$f),a        ;       0.75
    sub x1,a
    move a,y1
    mpy x0,y1,a
    asl a
    move a,x0
    move x:(r3+$4),y1       ;       Level
    mpy x0,y1,a
    asr #$2,a,a             ;       an oscillator's level: a quarter of the word
    tfr a,b
    move r3,a
    move x:(r3+$10),x0
    add x0,a
    move a1,r3              ;       r3 -> past the data
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
