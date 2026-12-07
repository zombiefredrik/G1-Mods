; CZ (G1-Mods, frame8's variant 20): Casio's phase distortion, after the uPD933 as read in MAME
; (Devin Acker, BSD-3).
;   inputs 0 Master, 1 DCW CV        output 0 Out
;   parameters 0 Pitch, 1 Fine, 2 Wave A (0-6), 3 Wave B (0-7), 4 Window (0-5), 5 DCW, 6 Level
; Audio rate. A slave oscillator: Master brings the master's increment (a MasterOsc's; E4's,
; 329.6 Hz, when nothing is plugged in), Pitch and Fine are a ratio to it (their routines send
; 2^((v - 64) / 12) as 8.16 and 2^((v - 64) / 1200) / 2, so the code only multiplies).
; A cosine read through a bent phase: the DCW (the depth, plus 4 * its CV) moves the pivot of a
; phase map of straight pieces, so every wave is a sine at DCW 0 and its namesake at the top.
; Wave A and B take turns, a period each (the CZ's "1 + 2"); Wave B 0 is "as A", 1-7 the waves.
; Waves 0-6: Saw (a fast rise to the pivot, a slow fall), Square (rise, hold, the same upside
; down), Pulse (a whole cycle squeezed into twice the pivot, then held), DblSine (a cycle in
; each part), SawPulse (half a cycle, a squeezed half, held), Reso (the frequency times 1 + 16
; DCW, synced to the period: the resonance sweep), DblPulse (the pulse at twice the frequency).
; Windows 0-5: none, Saw (fades over the period), Tri (peaks in the middle), Trap (holds, fades
; over the second half), Pulse (fades over the first half, silent after), DblSaw (two fades).
; The chip limits the DCW at high pitches (the pivot at least 4.8 times the increment): kept,
; it keeps narrow pulses audible and tames the aliasing. Nothing else does: the CZ had nothing.
; Units: u = the phase / 2 (0..$7FFFFF a period), H = $400000 (half), d = DCW / 2, the pivot
; p = H - d. The phase map's g (0..$7FFFFF) goes to -cos(2 pi g) by a parabolic sine.
; X data (21 words): [0] Pitch's ratio, [1] Fine's, [2] Wave A, [3] Wave B, [4] Window (whole
; numbers), [5] DCW, [6] Level (fractions; all written by their routines), [7] the phase (one
; period is the whole word), [8] which of the two waves this period has, [9] the increment,
; [10] u, [11] d, [12] p, [13] $400000, [14] $7FFFFF, [15] 0.225, [16] $7F0000, [17] 0,
; [18] $3FFFFF, [19] 1, [20] 21.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it.

    move x:$0,x0            ; @in0  x0 = the master's increment
    move x:(r3),y0          ; Pitch's ratio
    mpy y0,x0,a
    asl #$6,a,a
    move a,x0
    move x:(r3+$1),y0       ; Fine's, halved
    mpy y0,x0,a
    asl a                   ; inc: one cycle = the 24-bit word
    move a,x:(r3+$9)
; --- d = clamp(dcw + 4 cv) / 2, limited to H - 5 inc (the chip's pitch limit); p = H - d
    move x:$0,y1            ; @in1  y1 = DCW CV
    move y1,a
    asl #$2,a,a
    move x:(r3+$5),x1
    add x1,a
    move x:(r3+$10),x1
    cmp x1,a
    tgt x1,a
    move x:(r3+$11),x1
    tst a
    tmi x1,a
    asr a
    move a1,x1              ; d from the knob
    move x:(r3+$9),b
    move b,y0
    asl #$2,b,b
    add y0,b                ; 5 inc
    move x:(r3+$d),a
    sub b,a                 ; the limit
    move x:(r3+$11),y0
    tst a
    tmi y0,a
    move x1,b
    cmp b,a                 ; limit - d
    tlt a,b                 ; d = min(d, limit)
    move b1,x:(r3+$b)
    move x:(r3+$d),a
    sub b,a
    move a1,x:(r3+$c)       ; p, >= $8000
; --- the phase; u = the phase / 2; a wrap turns to the other wave
    move x:(r3+$9),x0
    move x:(r3+$7),a
    move a1,b
    lsr b
    move b1,x1              ; the old u
    add x0,a
    move a1,x:(r3+$7)       ; the new phase (wraps in a1)
    lsr a
    move a1,x0
    move x0,x:(r3+$a)
    move x0,a               ; u, clean
    cmp x1,a
    bge same
    move x:(r3+$8),b
    move x:(r3+$13),x1      ; 1
    eor x1,b
    move b1,x:(r3+$8)
; --- the wave this period: A, or B every other period when B is not 0
same:
    move x:(r3+$2),a
    move x:(r3+$8),b
    tst b
    beq wsel
    move x:(r3+$3),b
    tst b
    beq wsel
    sub #<$1,b              ; B's wave is one less than its value
    tfr b,a
wsel:
    move x:(r3+$a),x0       ; x0 = u, y0 = p for the cases
    move x:(r3+$c),y0
    tst a
    beq saw
    cmp #<$1,a
    beq squ
    cmp #<$2,a
    beq pul
    cmp #<$3,a
    beq dsn
    cmp #<$4,a
    beq swp
    cmp #<$5,a
    beq res
; --- DblPulse: v = u mod H; v < p: g = (v / p) H, else hold
    move x0,a
    move x:(r3+$12),x1
    and x1,a
    cmp y0,a
    bge hold
    clr b
    move y0,x0
    bra divh
hold:
    move x:(r3+$e),a
    bra cosn
; --- Saw: u < p: g = (u / p) H, else H + ((u - p) / (1 - p)) H
saw:
    move x0,a
    cmp y0,a
    bge saw2
    clr b
    move y0,x0
    bra divh
saw2:
    move x:(r3+$e),b
    sub y0,b
    move x:(r3+$13),x1      ; 1
    add x1,b
    move b1,x0              ; 1 - p
    sub y0,a                ; u - p
    move x:(r3+$d),b
    bra divh
; --- Square: v = u mod H; v < p: g = (v / p) H, else H - 1; plus H in the second half
squ:
    move x0,a
    move x:(r3+$12),x1
    and x1,a
    move x0,b
    move x:(r3+$d),x1
    and x1,b                ; the half's base
    cmp y0,a
    bge squ2
    move y0,x0
    bra divh
squ2:
    move x:(r3+$12),a
    add b,a
    bra cosn
; --- Pulse: u / 2 < p: g = (u / 2) / p (a whole cycle in 2 p), else hold
pul:
    move x0,a
    lsr a
    cmp y0,a
    bge hold
    clr b
    move y0,x0
    bra divf
; --- DblSine: u < p: g = u / p, else (u - p) / (1 - p): a whole cycle in each part
dsn:
    move x0,a
    cmp y0,a
    bge dsn2
    clr b
    move y0,x0
    bra divf
dsn2:
    move x:(r3+$e),b
    sub y0,b
    move x:(r3+$13),x1      ; 1
    add x1,b
    move b1,x0
    sub y0,a
    clr b
    bra divf
; --- SawPulse: u < H: g = u; u - H < p: H + ((u - H) / p) H; else hold
swp:
    move x0,a
    move x:(r3+$d),x1
    cmp x1,a
    blt cosn
    sub x1,a
    cmp y0,a
    bge hold
    move y0,x0
    move x:(r3+$d),b
    bra divh
; --- Reso: g = u + 32 u d mod 1 (frequency x (1 + 16 dcw), synced to the period)
res:
    move x:(r3+$b),y1
    mpy x0,y1,a             ; u d
    lsl #$5,a
    add x0,a
    move x:(r3+$e),x1
    and x1,a
    bra cosn
; --- the division: a = n < x0 = dv, 24 steps, q = n / dv in a0; g = b + q H (divh) or b + q (divf)
divh:
    andi #$fe,ccr
    rep #<$18               ; rep #24
    div x0,a
    move a0,a
    lsr a
    add b,a
    bra cosn
divf:
    andi #$fe,ccr
    rep #<$18               ; rep #24
    div x0,a
    move a0,a
    add b,a
; --- cos(2 pi g) = sin(2 pi (g - 1/4)) by the parabolic sine (as TZFM)
cosn:
    lsl a                   ; 2 g: one cycle = the 24-bit word
    move x:(r3+$d),x1
    sub x1,a                ; - a quarter
    move a1,x0              ; p in [-1, 1)
    move x0,a
    abs a
    move x:(r3+$e),b
    sub a,b                 ; 1 - |p|
    move b,y0
    mpy y0,x0,a             ; p (1 - |p|), within +-0.25
    asl #$2,a,a             ; s
    move a,x0
    abs a
    move a,y0               ; |s|
    mpy y0,x0,a             ; s |s|
    move x0,b
    sub b,a                 ; s |s| - s
    move a,x1
    move x:(r3+$f),y1
    mpy y1,x1,a
    add x0,a                ; s'
; --- the window: gain from u, 1.0 = $7fffff
    move a,y1               ; s
    move x:(r3+$a),x0
    move x:(r3+$4),a
    tst a
    beq wnone
    cmp #<$1,a
    beq wsaw
    cmp #<$2,a
    beq wtri
    cmp #<$3,a
    beq wtrap
    cmp #<$4,a
    beq wpul
    move x0,a               ; DblSaw: 2 (u mod H)
    move x:(r3+$12),x1
    and x1,a
    lsl a
    bra wmul
wsaw:
    move x:(r3+$e),a
    sub x0,a                ; 1 - u
    bra wmul
wtri:
    move x0,a
    move x:(r3+$12),x1
    and x1,a
    lsl a                   ; 2 (u mod H)
    move x0,b
    move x:(r3+$d),x1
    cmp x1,b
    blt wmul                ; the first half rises
    move x:(r3+$e),b
    sub a,b
    tfr b,a                 ; the second falls
    bra wmul
wtrap:
    move x0,b
    move x:(r3+$d),x1
    cmp x1,b
    blt wnone               ; the first half holds
    move x0,a
    move x:(r3+$12),x1
    and x1,a
    lsl a
    move x:(r3+$e),b
    sub a,b
    tfr b,a
    bra wmul
wpul:
    move x0,a
    move x:(r3+$d),x1
    cmp x1,a
    bge wzero               ; the second half is silent
    lsl a                   ; 2 u
    move x:(r3+$e),b
    sub a,b
    tfr b,a
    bra wmul
wzero:
    clr a
wmul:
    move a,x1
    mpy y1,x1,a             ; s x gain
    bra out
wnone:
    move y1,a
; --- Level, at an oscillator's level
out:
    move a,x0
    move x:(r3+$6),y1
    mpy x0,y1,a
    asr #$2,a,a             ; a quarter of the word
    tfr a,b
    move r3,a
    move x:(r3+$14),x0
    add x0,a
    move a1,r3              ; r3 -> past the data
    nop                     ; the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
