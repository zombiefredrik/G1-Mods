; LPG (G1-Mods, frame8's variant 4): a vactrol low pass gate, after the Buchla 292.
;   inputs 0 In, 1 Ping, 2 CV        output 0 Out
;   parameters 0 Decay, 1 Level, 2 VCA, 3 Ring, 4 Ping
; Audio rate. The gate's amount c is Level + CV * 4, held to 0..1, and a vactrol v follows it:
; up in about 2 ms, down by Decay, slower while it is bright and quicker at the end
; (k = kshort (2 - v^4), after the LPGEnvelope of Mutable Instruments' Plaits, MIT). v opens a
; state variable lowpass (its cutoff follows v^4, so the tone falls much faster than v) and a
; VCA of its own, slower vactrol (a quarter of the fall: the loudness lingers after the tone).
; VCA sets how much of the gate is VCA: 0 a filter only, 127 filter and VCA.
; Ping: a rising edge there (a gate, a trigger, whatever its length) opens the vactrol for 3 ms
; to the Ping knob's height and strikes the filter once, which rings by Ring: with nothing at In
; the module is a plucked voice of its own. A rising CV strikes the filter too, in proportion.
; As the gate closes a little of In's top passes by the filter (Plaits' colour).
; X data (29 words): [0] Decay as kshort, [1] Level, [2] VCA, [3] Ring as the filter's damping
; q / 2, [4] Ping (written by their routines), [5] the ping is held (not armed), [6] v, [7] the
; lowpass, [8] the bandpass, [9] the ping's samples left, [10] the VCA's vactrol, [11] and [12]
; words to use, [13] In, [14] 1 ($7FFFFF), [15] 0.1 and [16] 0.05 (the ping fires above the one
; and is armed again below the other), [17] 290 (3 ms), [18] 1 as a count, [19] 0.25 (the ping's
; strike), [20] 0.2 (a rising CV's strike, a sample), [21] 0.005 (the vactrol's rise), [22] 0.5
; (the cutoff's factor at v = 1, about 10 kHz), [23] 0.2 (the top that passes by), [24] 0.002
; (the lowest cutoff, about 30 Hz), [25] 0.4 (the highest factor the filter takes), [26] 1/3,
; [27] 0.75, [28] 29.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it.

    move x:$0,x0            ; @in0  x0 = In
    move x0,x:(r3+$d)
; --- the ping: a rising edge starts 3 ms of open gate and strikes the bandpass once
    move x:$0,y0            ; @in1  y0 = Ping
    tfr y0,a
    move x:(r3+$f),x1       ;       0.1
    cmp x1,a
    ble plow
    move x:(r3+$5),b        ;       held already?
    tst b
    bne pdone
    move x:(r3+$e),x1
    move x1,x:(r3+$5)       ;       held
    move x:(r3+$11),x1
    move x1,x:(r3+$9)       ;       3 ms to go
    move x:(r3+$8),b
    move x:(r3+$13),x1
    add x1,b
    move b,x:(r3+$8)        ;       the strike
    bra pdone
plow:
    move x:(r3+$10),x1      ;       0.05
    cmp x1,a
    bgt pdone
    clr b
    move b,x:(r3+$5)        ;       armed again
pdone:
; --- c = Level + CV * 4, 0..1; the ping's height while it runs
    move x:$0,y1            ; @in2  y1 = CV
    tfr y1,b
    asl #$2,b,b
    move x:(r3+$1),x1       ;       Level
    add x1,b
    tst b
    clr b iflt
    move x:(r3+$e),x1       ;       1
    cmp x1,b
    ble cok
    move x1,b
cok:
    move x:(r3+$9),a        ;       the ping's samples left
    tst a
    beq noping
    move x:(r3+$12),x1
    sub x1,a
    move a,x:(r3+$9)
    move x:(r3+$4),b        ;       c = Ping
noping:
; --- the vactrol: v += (c - v) k
    move x:(r3+$6),a        ;       v
    sub a,b                 ;       d = c - v
    move b,x:(r3+$b)
    tst b
    bge rise
    move a,y0               ;       falling: k = kshort (2 - v^4)
    mpy y0,y0,a
    move a,y0
    mpy y0,y0,a             ;       v^4
    move a,y1
    move x:(r3+$e),a
    sub y1,a
    move a,y1               ;       1 - v^4
    move x:(r3),x1          ;       kshort
    mpy y1,x1,a
    add x1,a
    move a,x1
    bra step
rise:
    move x:(r3+$9),a        ;       rising: a strike into the bandpass, unless the ping gave its own
    tst a
    bne risek
    move b,y1
    move x:(r3+$14),x1      ;       0.2 of the step, a sample: the whole rise sums to one impulse
    mpy y1,x1,a
    move x:(r3+$8),b
    add a,b
    move b,x:(r3+$8)
risek:
    move x:(r3+$15),x1      ;       k = 0.005
step:
    move x:(r3+$b),y1       ;       d
    mpy y1,x1,b
    move x:(r3+$6),a
    add a,b
    move b,x:(r3+$6)        ;       v
    move b,y0               ;       y0 = v
; --- the VCA's vactrol: up with v, down at a quarter of kshort
    move x:(r3+$a),a
    sub b,a
    ble vup
    move a,x1
    move x:(r3),y1          ;       kshort
    mpy y1,x1,b
    asr #$2,b,b
    move x:(r3+$a),a
    sub b,a
    move a,x:(r3+$a)
    bra vdone
vup:
    move y0,x:(r3+$a)
vdone:
; --- the cutoff's factor f = 0.002 + 0.5 v^4, at most 0.4
    mpy y0,y0,a
    move a,y0
    mpy y0,y0,a             ;       v^4
    move a,x1
    move x:(r3+$16),y1
    mpy y1,x1,a
    move x:(r3+$18),b
    add a,b
    move x:(r3+$19),x1
    cmp x1,b
    ble fok
    move x1,b
fok:
    move b,y0               ;       y0 = f
    move x:(r3+$3),b        ;       Ring: q / 2
    asl b
    move b,y1               ;       y1 = q
; --- the filter: lp += f bp; hp = In - lp - q bp; bp += f hp
    move x:(r3+$7),a        ;       lp
    move x:(r3+$8),x1       ;       bp
    mpy x1,y0,b
    add a,b
    move b,x:(r3+$7)        ;       the new lp
    tfr b,a
    move x0,b               ;       In
    sub a,b
    mpy y1,x1,a             ;       q bp
    sub a,b                 ;       hp
    move b,x1
    mpy x1,y0,b             ;       f hp
    move x:(r3+$8),a
    add a,b                 ;       the new bp
    move b,x0               ;       rounded: bp - bp^3 / 3
    mpy x0,x0,a
    move a,y0
    mpy y0,x0,a
    move a,x1
    move x:(r3+$1a),y1      ;       1/3
    mpy y1,x1,a
    sub a,b
    move b,x:(r3+$8)
    move x:(r3+$7),x0       ;       the lowpass, rounded the same
    mpy x0,x0,a
    move a,y0
    mpy y0,x0,a
    move a,x1
    mpy y1,x1,a
    move x0,b
    sub a,b
    move b,x0               ;       x0 = the filter's output
; --- In's top past the filter as the gate closes: out = lp + bleed (In - lp),
;     bleed = (t^2 + (1 - t^2) h) h^3, t = 1 - v, h = 0.2
    move x:(r3+$6),y1       ;       v
    move x:(r3+$e),a
    sub y1,a
    move a,y0
    mpy y0,y0,a             ;       t^2
    move a,x:(r3+$b)
    move x:(r3+$17),y1      ;       h
    move x:(r3+$e),b
    sub a,b
    move b,x1
    mpy y1,x1,a             ;       (1 - t^2) h
    move x:(r3+$b),b
    add a,b
    move b,x1
    mpy y1,x1,a
    move a,x1
    mpy y1,x1,a
    move a,x1
    mpy y1,x1,a
    move a,y1               ;       y1 = bleed
    move x:(r3+$d),b        ;       In
    move x0,a
    sub a,b
    move b,x1
    mpy y1,x1,b
    add a,b
    move b,x0
; --- the VCA: gain = (1 - VCA) + VCA s, s = vs^2 (3 - 2 vs) of its own vactrol
    move x:(r3+$a),y1       ;       vs
    move y1,x1
    mpy y1,x1,a             ;       vs^2
    move a,x1
    move y1,b
    asr b
    move x:(r3+$1b),a       ;       0.75
    sub b,a
    move a,y0
    mpy x1,y0,a
    asl #$2,a,a             ;       s
    move a,y1
    move x:(r3+$2),x1       ;       VCA
    mpy y1,x1,a
    move x:(r3+$e),b
    sub x1,b
    add a,b                 ;       the gain
    move b,y1
    mpy x0,y1,b             ;       Out
    move r3,a
    move x:(r3+$1c),x0
    add x0,a
    move a1,r3              ;       r3 -> past the data
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
