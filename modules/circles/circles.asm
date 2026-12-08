; Circles (G1-Mods, frame8's variant 23): a modal resonator of 16 partials, in the manner of Mutable
; Instruments' Rings (not its code: the partials' laws here are our own).
;   inputs 0 Master, 1 Struct CV, 2 Bright CV, 3 Damp CV, 4 In        output 0 Out
;   parameters 0 Pitch, 1 Structure, 2 Brightness, 3 Damping, 4 Position, 5 Level
; Audio rate. In is the exciter (noise through an envelope, a click, anything); the pitch comes
; from Master (a MasterOsc's; E4's, 329.6 Hz, when nothing is plugged in) times Pitch's ratio
; (its routine sends 2^((v - 64) / 12) as 8.16).
; Each partial n is a two-pole resonator, y = 2 r cos(w) y1 - r^2 y2 + g x, at
; f_n = f0 n (1 + 3.84 s^2 (n/16)^2): Structure s takes it from a string (0) to a bell (at 1 the
; sixteenth partial is at 4.8 times its place). Damping d: r_n = 1 - eps (1 + 4 n/16), eps =
; (1 - d)^4 / 1000 + 4e-6, so the high partials die first. Brightness b: the gain falls with n
; as 1 - 2 (n/16) (1 - b), down to none. Position p: the gain follows |sin(pi n (0.03 + p/2))|,
; the comb of where a string is struck. A partial past 0.9 of Nyquist is silent. The three CVs
; add to their knobs, 4 times, held to 0..1.
; One partial's c = r cos(w) / 4, r^2 and g are worked out again every fourth sample (all 16 in
; 64 samples, 1.5 kHz each); the resonators run every sample.
; X data (128 words): [0] Pitch's ratio, [1] Structure, [2] Brightness, [3] Damping, [4]
; Position, [5] Level (fractions; all written by their routines), [6] the count 0..63, [7] the
; partial being worked out, [8] f0 / fs, [9]-[11] Structure, Brightness and Damping with their
; CVs, [12] n/16, [13] 2 f_n / fs, [14] r_n, [15] the gain so far, [16] not used, [17] a word
; to use, [18]-[28] constants (build.py names them), [29]-[30] not used, [31] 128, [32]-[47]
; n/16 for n = 1..16, [48]-[127] the partials, five words each: c, y1, r^2, y2, g.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it. r2 points into the table and walks the partials.

    move x:$0,x0            ; @in0  x0 = the master's increment, four times
; --- the count; every fourth sample one partial's coefficients
    move x:(r3+$6),a
    add #<$1,a
    and #<$3f,a
    move a1,x:(r3+$6)
    move a1,x1
    and #<$3,a
    tst a
    bne reson
    tfr x1,a
    asr #$2,a,a
    move a1,x:(r3+$7)       ; the partial, 0..15
; --- f0 / fs from the master and Pitch's ratio
    move x:(r3),y0          ; Pitch's ratio
    mpy y0,x0,a
    asl #$6,a,a             ; f0 / fs
    move a,x:(r3+$8)
; --- the three CVs onto their knobs, clamped 0..1
    move x:$0,y1            ; @in1  y1 = Struct CV
    move y1,a
    asl #$2,a,a
    move x:(r3+$1),x1
    add x1,a
    tst a
    bge sc1
    clr a
sc1:
    move x:(r3+$12),x1
    cmp x1,a
    ble sc2
    move x1,a
sc2:
    move a,x:(r3+$9)
    move x:$0,y1            ; @in2  y1 = Bright CV
    move y1,a
    asl #$2,a,a
    move x:(r3+$2),x1
    add x1,a
    tst a
    bge bc1
    clr a
bc1:
    move x:(r3+$12),x1
    cmp x1,a
    ble bc2
    move x1,a
bc2:
    move a,x:(r3+$a)
    move x:$0,y1            ; @in3  y1 = Damp CV
    move y1,a
    asl #$2,a,a
    move x:(r3+$3),x1
    add x1,a
    tst a
    bge dc1
    clr a
dc1:
    move x:(r3+$12),x1
    cmp x1,a
    ble dc2
    move x1,a
dc2:
    move a,x:(r3+$b)
; --- u = n/16 from its table
    move r3,a
    add #<$20,a             ; the table of n/16
    move x:(r3+$7),x0
    add x0,a
    move a1,r2
    nop
    move x:(r2),x0
    move x0,x:(r3+$c)
; --- q = 2 f_n / fs = 32 (f0/fs) u (1 + 3.84 s^2 u^2)
    move x:(r3+$9),y0
    mpy y0,y0,a
    move a,y0               ; s^2
    mpy x0,x0,a
    move a,x1               ; u^2
    mpy x1,y0,a
    move a,x1
    move x:(r3+$13),y1
    mpy y1,x1,a             ; 0.96 s^2 u^2
    asl #$2,a,a             ; 3.84 s^2 u^2
    move x:(r3+$12),x1
    add x1,a                ; stretch, 1 .. 4.84, in the accumulator
    move x:(r3+$8),y1
    mpy x0,y1,b             ; (f0/fs) u
    asl #$5,b,b             ; 32 (f0/fs) u = 2 f_n/fs for the polynomial (< 1 for any sane pitch)
    move b,x1
    move a1,y0              ; the fraction of the stretch
    move a2,x:(r3+$11)      ; its integer part (0..4)
    mpy x1,y0,a             ; q * frac
    move x:(r3+$11),b
    tst b
    beq qi0
    add x1,a                ; + q * int (1..4 additions)
    sub #<$1,b
    tst b
    beq qi0
    add x1,a
    sub #<$1,b
    tst b
    beq qi0
    add x1,a
    sub #<$1,b
    tst b
    beq qi0
    add x1,a
qi0:
    move x:(r3+$14),x1
    cmp x1,a
    ble qok
    move x1,a               ; muted below through the gain
qok:
    move a,x:(r3+$d)
; --- r_n = 1 - eps (1 + 4u), eps = d^4 1e-3 + 4e-6, d = 1 - damping
    move x:(r3+$b),x0
    move x:(r3+$12),a
    sub x0,a
    move a,x0
    mpy x0,x0,a
    move a,x0               ; d^2
    move x:(r3+$15),a
    add x0,a
    asr #$4,a,a
    move a,x:(r3+$f)        ; G = (d^2 + 0.25)/16: level compensation
    mpy x0,x0,a
    move a,x0
    move x:(r3+$16),y0
    mpy y0,x0,a
    move x:(r3+$17),b
    add a,b                 ; eps
    move x:(r3+$c),x0
    move b,y1
    mpy x0,y1,a
    asl #$2,a,a             ; 4 u eps
    add a,b                 ; eps (1 + 4u)
    move x:(r3+$12),a
    sub b,a
    move a,x:(r3+$e)        ; r_n
; --- gain: G * brightness weight * position weight, 0 when muted
    move x:(r3+$a),x0
    move x:(r3+$12),a
    sub x0,a
    move a,x0               ; 1 - b
    move x:(r3+$c),y0
    mpy y0,x0,a
    asl a                   ; 2 u (1 - b)
    move x:(r3+$12),b
    sub a,b                 ; w_b = 1 - 2u(1 - b)
    tst b
    bge wb
    clr b
wb:
    move b,x1
    move x:(r3+$f),y1
    mpy y1,x1,a
    move a,x:(r3+$f)        ; G w_b: a flat g gives each mode an impulse amplitude ~ 1/n, a string
    move x:(r3+$4),x0       ; position weight |sin(pi pos n)|, pos = 0.03 + knob/2 (the knob's
    mpy y0,x0,a             ; bottom is not the dead bridge): the sine as 4p(1 - |p|) on
    asl #$3,a,a             ; p = (pos n) mod 2, the word's own wrap
    move x:(r3+$18),x1
    mac x1,y0,a             ; + 0.06 u = 0.03 n / 8
    move a1,x0              ; mod 2
    move x0,a
    abs a
    move x:(r3+$12),b
    sub a,b
    move b,y0
    mpy y0,x0,a
    asl #$2,a,a
    abs a
    move a,x1
    move x:(r3+$f),y1
    mpy y1,x1,a             ; g
    move x:(r3+$d),b
    move x:(r3+$14),x1
    cmp x1,b
    blt gok
    clr a                   ; muted
gok:
    move a,x:(r3+$f)
; --- c = r cos(2 pi f_n/fs) / 4 by the polynomial in z = q^2, then store c, r^2, g
    move x:(r3+$d),x0
    mpy x0,x0,a
    move a,x1               ; z
    move x:(r3+$19),y1
    move x:(r3+$1a),a
    mac y1,x1,a
    move a,y1
    move x:(r3+$1b),a
    mac y1,x1,a
    move a,y1
    move x:(r3+$1c),a
    mac y1,x1,a
    move a,y1
    move x:(r3+$15),a
    mac y1,x1,a             ; cos/4
    move a,x1
    move x:(r3+$e),y1
    mpy y1,x1,a             ; c
    move r3,b
    add #<$30,b
    move x:(r3+$7),x0
    add x0,b
    add x0,b
    add x0,b
    add x0,b
    add x0,b                ; the partial's five words
    move b1,r2
    nop
    move a,x:(r2)+          ; c
    move y1,x0
    mpy x0,y1,a
    move a,x:(r2+$1)        ; r^2
    move x:(r3+$f),a
    move a,x:(r2+$3)        ; g
; --- the resonators, every sample: y = 8 c y1 - r^2 y2 + g x
reson:
    move x:$0,y0            ; @in4  y0 = In, the exciter
    lua (r3+$30),r2
    clr b
    move x:(r2)+,x1         ; partial 1: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 2: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 3: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 4: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 5: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 6: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 7: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 8: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 9: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 10: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 11: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 12: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 13: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 14: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 15: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move x:(r2)+,x1         ; partial 16: c
    move x:(r2)+,y1         ; y1
    mpy y1,x1,a x:(r2)+,x0  ; c y1; x0 = r^2
    asl #$3,a,a
    move x:(r2),x1          ; y2
    mac -x1,x0,a
    move y1,x:(r2)+         ; y2 = the old y1
    move x:(r2)+,x1         ; g
    mac x1,y0,a
    add a,b
    move a,x:(r2-$4)        ; y1 = y
    move b,x1
    move x:(r3+$5),y1       ; Level
    mpy y1,x1,a
    tfr a,b
    move r3,a
    move x:(r3+$1f),x0
    add x0,a
    move a1,r3              ; r3 -> past the data
    nop                     ; the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
