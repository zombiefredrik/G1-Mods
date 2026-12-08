; Kick9 (G1-Mods, frame8's variant 27): a bass drum of the TR-909's kind, from Mutable
; Instruments' Plaits (synthetic_bass_drum.h, Emilie Gillet, MIT; "inadvertently 909-ish"): an
; oscillator whose pitch an envelope pulls, through a one-sided VCA, with a click and a breath
; of noise at the strike. Written again here in 24-bit fixed point; not its sustain mode.
;   inputs 0 Trig, 1 Accent, 2 Pitch       output 0 Out
;   parameters 0 Tune, 1 Decay, 2 Tone, 3 Punch, 4 Bend, 5 Dirt, 6 Accent, 7 Level
; As the Kick, the model runs at 24 kHz, a quarter of the G1's rate, a quarter of it each
; sample; the output holds each value for its four samples (what that folds over is 50 dB under
; a wave this low). The turns, in order:
;   1  the noise's generator, the attack noise (it through a low-pass), the wave: a phase from
;      -1 to 1, its triangle, a sine from that by a polynomial, and Dirt's share of the triangle
;      and of noise in the phase; the mix of the last VCA output, the click and the attack noise
;   2  the FM envelope's low-pass, the click (a slope, less its low-pass, through a resonant
;      low-pass at 5 kHz), and the phase's step: the pitch by 1 + 3.5 Punch times the FM
;      envelope, or held at a quarter turn while the FM pulse lasts (1.3 ms)
;   3  the body's and the transient's envelopes through their low-passes, the VCA
;      (3 s / (2 + |s|) + 0.3 e, s = (wave - 0.6) e: a division of 14 steps on the gain), and
;      the pulse: for 1 ms the envelopes hold and the click's slope falls; after it they decay
;      (Decay, and 5 ms for the transient) and the slope rises: the click
;   4  the tone filter and the output; Trig (looked at here: a trigger must last four samples):
;      a strike sets the three envelopes, higher with the Accent input by the Accent knob's
;      share, and both pulses; else the pitch (Tune's, moved by the Pitch input, a semitone
;      $8000), the tone filter's factor and Dirt's share from it.
; What Plaits' one-poles are a sample at 48 kHz is the same time constant a step here. Ours and
; not Plaits': the dirty wave is the triangle (Plaits': a rounder one), the attack noise is
; about 0 and has no high-pass, a plain strike is 0.6 of a full one (Plaits': 0.3).
; The click's filter, the mix and the tone filter run at 1/4 of the model's levels.
; X data (63 words):
; [0] whose turn it was, [1] 1, [2] 0.4 of the Accent knob, [3] 0.6: a plain strike,
; [4] the click's fall, 0.19 a step, [5] the tone filter's factor, [6] its state, [7] Level,
; [8] the output, [9] Trig's last value, [10] 1/6, [11] $00ffff, [12] the cubic's, [13] four,
; [14] coefficients,, [15] 2^f / 2, [16] F0 (Tune), [17] 0.28: 840 Hz,
; [18] 2^(9 tone) / 512 (Tone), [19] Dirt, [20] $0343fd: the noise's multiplier,
; [21] the noise's state, [22] 0.35: the attack noise's level, [23] 0.0975: its low-pass,
; [24] the attack noise, [25] 0.004: the phase noise's low-pass, [26] the phase noise,
; [27] Dirt, less at a high pitch, [28] the phase, -1 to 1, [29] the sine's three,
; [30] coefficients, [31] / 2, [32] the wave, [33] Tone, [34] the mix / 4,
; [35] 0.19: the envelopes' low-pass, [36] the FM envelope's low-pass,
; [37] 0.078: the click's high-pass, [38] its state, [39] the click's low-pass's states:,
; [40] its (r + g) / 2, [41] the other state, [42] its h, [43] its g, [44] the click / 4,
; [45] the FM pulse's steps left, [46] the FM envelope's decay a step (Bend),
; [47] the FM envelope, [48] Punch * 3.5 / 4, [49] the pitch F0', [50] 0.19 again,
; [51] the body envelope's low-pass, [52] the transient envelope's, [53] 0.3, [54] 0.075,
; [55] the VCA's output / 4, [56] the pulse's steps left,
; [57] the body envelope's decay a step (Decay), [58] the body envelope,
; [59] 1/120: the transient envelope's decay, [60] the transient envelope,
; [61] the click's rise, 0.75 a step, [62] the click's slope.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it.

    move x:(r3),x0            ;       whose turn it was
    tfr x0,a
    add #<$1,a
    and #<$3,a
    move a1,x:(r3)
    cmp #<$1,a
    blt ph1
    beq ph2
    cmp #<$2,a
    beq ph3
; === 4: the tone filter, the output; a strike, or the pitch
    lua (r3+$5),r2
    move x:(r3+$22),a
    move x:(r2)+,y1
    move x:(r2),b
    sub b,a
    move a,x0
    mac x0,y1,b
    move b,x:(r2)+ b,y0
    move x:(r2)+,x0
    mpy y0,x0,a
    move a,x:(r2)+
    move x:$0,y1            ; @in0  y1 = Trig
    move x:(r2),a          ;       a = its last value
    move y1,x:(r2)+
    tst a
    bgt nohit               ;       Trig was high already
    tfr y1,a
    tst a
    ble nohit               ;       Trig is low
; --- the strike: the envelopes at 0.6 + 0.4 accent, the FM envelope at 1, both pulses
    move x:$0,x0            ; @in1  Accent, as it is now
    tfr x0,b
    tst b
    clr b iflt
    asl #$2,b,b             ;       a full control level (1/4) is 1
    move x:(r3+$1),x0
    cmp x0,b
    tgt x0,b                ;       at most 1
    move x0,x:(r3+$2f)
    move b,x0
    move x:(r3+$2),y0             ;       the knob: what an accented strike adds
    mpy y0,x0,b
    move x:(r3+$3),y0           ;       the plain strike
    add y0,b
    move b,x:(r3+$3a)
    move b,x:(r3+$3c)
    clr a
    add #<$18,a             ;       24 steps: 1 ms of pulse
    move a1,x:(r3+$38)
    add #<$7,a              ;       31 steps: 1.3 ms of FM pulse
    move a1,x:(r3+$2d)
    bra join
; --- the pitch: F0' = F0 * 2^(octaves): the octaves * 2^16 in a word, whole ones above the fraction
nohit:
    move x:$0,x0            ; @in2  Pitch
    move x:(r2)+,y0          ;       1/6: a semitone is 2^-8, an octave 12 of them, / 128
    mpy y0,x0,a
    move #$fb,x0
    cmp x0,a
    tlt x0,a                ;       at least -5
    move #$6,x0
    cmp x0,a
    tgt x0,a                ;       at most 6
    move a1,x1
    tfr x1,b x:(r2)+,y0
    asr #$10,b,b            ;       b1 = the whole octaves
    and y0,a
    asl #$7,a,a
    move a1,x0              ;       x0 = the fraction of an octave
    move x:(r2)+,y1
    mpy x0,y1,a x:(r2)+,y1
    add y1,a
    move a,y1
    mpy x0,y1,a x:(r2)+,y1
    add y1,a
    move a,y1
    mpy x0,y1,a x:(r2)+,y1
    add y1,a x:(r2)+,x0       ;       2^fraction / 2
    move a,y1
    mpy x0,y1,a
    asr #$4,a,a
    add #<$5,b
    asl b1,a,a              ;       times 2^(octaves + 1)
    move x:(r2)+,x0
    cmp x0,a
    tgt x0,a                ;       at most 840 Hz
    move a,x0
    move x0,x:(r3+$31)
; --- the tone filter's factor, 4 f0 2^(9 tone), at most 1; Dirt, less by half the pitch
    move x:(r2)+,y1
    mpy x0,y1,b
    asl #$8,b,b
    move b,x:(r3+$5)
    asr a
    move x:(r3+$1),b
    sub a,b
    move b,x0
    move x:(r2)+,y1
    mpy x0,y1,a
    move a,x:(r3+$1b)
    bra join
; === 1: the noise, the wave, the mix
ph1:
    lua (r3+$14),r2
    move x:(r2)+,y0         ;       x = x * $0343fd
    move x:(r2),x0
    mpy y0,x0,a
    asr a
    move a0,x:(r2)+
    move a0,x0              ;       x0 = the noise, -1 to 1
    move x:(r2)+,y1
    mpy x0,y1,a x:(r2)+,y1
    move x:(r2),b
    sub b,a
    move a,x1
    mac y1,x1,b
    move b,x:(r2)+            ;       the attack noise
    move x:(r2)+,y1
    move x:(r2),b
    tfr x0,a
    asr a
    sub b,a
    move a,x1
    mac y1,x1,b
    move b,x:(r2)+ b,y1       ;       y1 = the phase noise
    move x:(r2)+,x0
    mpy x0,y1,a
    asl a
    move x:(r2)+,b
    add b,a
    move a1,x1
    tfr x1,a                ;       the phase and Dirt's noise, wrapped
    abs a
    move #$40,b
    sub a,b
    asl b                   ;       the triangle: 1 - 2 |phase|
    move b,x0
    mpy x0,x0,a x:(r2)+,y1    ;       the sine: t (a + b t^2 + c t^4)
    move a,y0
    mpy y1,y0,a x:(r2)+,y1
    add y1,a
    move a,y1
    mpy y1,y0,a x:(r2)+,y1
    add y1,a
    move a,y1
    mpy x0,y1,a
    asl a
    tfr x0,b
    sub a,b
    move b,x1
    move x:(r3+$1b),y0
    mac x1,y0,a             ;       and Dirt's share of the triangle in its place
    move a,x:(r2)+
; --- the mix: - the VCA's output - (the click + the attack noise) by the transient envelope and Tone
    move x:(r3+$2c),a
    move x:(r3+$18),b
    asr #$2,b,b
    add b,a
    move a,x0
    move x:(r3+$34),y0
    mpy y0,x0,a
    move a,x0
    move x:(r2)+,y0
    mpy y0,x0,a
    move x:(r3+$37),b
    add b,a
    neg a
    move a,x:(r2)+
    bra join
; === 2: the FM envelope's low-pass, the click's filter, the phase's step
ph2:
    lua (r3+$23),r2
    move x:(r2)+,y1
    move x:(r2),a
    move x:(r3+$2f),x0
    tfr x0,b
    sub a,b
    move b,x1
    mac y1,x1,a
    move a,x:(r2)+ a,y0     ;       y0 = the FM envelope, low-passed
; --- the click: the slope less its low-pass, through a low-pass at 5 kHz, q 2
    move x:(r2)+,y1
    move x:(r2),a
    move x:(r3+$3e),x0
    tfr x0,b
    sub a,b
    move b,x1
    mac y1,x1,a
    move a,x:(r2)+
    mac -y1,x1,b            ;       the slope less the low-pass's new value
    asr #$2,b,b
    move x:(r2)+,x0
    move x:(r2)+,y1
    mac -x0,y1,b
    mac -x0,y1,b            ;       - (r + g) s1
    move x:(r2)+,a
    sub a,b x:(r2)+,y1        ;       - s2
    move x0,x1              ;       x1 = s1
    move b,x0
    mpy x0,y1,b x:(r2)+,y1    ;       hp
    move b,x0
    mpy x0,y1,b             ;       g hp
    move a,x0               ;       x0 = s2
    tfr x1,a
    add b,a                 ;       a = bp
    add a,b
    move b,x:(r3+$27)
    move a,x1
    mpy y1,x1,b             ;       g bp
    tfr x0,a
    add b,a                 ;       lp
    move a,x:(r2)+
    add b,a
    move a,x:(r3+$29)
; --- the phase: held at a quarter turn while the FM pulse lasts, else a step of the pitch by
;     1 + 3.5 Punch times the FM envelope, which decays
    move x:(r2)+,a
    tst a
    bne fpulse
    move x:(r2)+,y1
    move x:(r2),x0
    tfr x0,a
    mac -x0,y1,a
    move a,x:(r2)+
    move x:(r2)+,x0
    mpy y0,x0,a
    asr a
    move #$10,x0            ;       1/8
    add x0,a
    move a,x0
    move x:(r2)+,y1
    mpy x0,y1,a
    asl a                   ;       F (1 + m) / 4: of a phase from -1 to 1
    move x:(r3+$1c),b
    add b,a
    move a1,x:(r3+$1c)             ;       and it wraps
    bra join
fpulse:
    sub #<$1,a
    move a1,x:(r3+$2d)
    move #$c0,x0            ;       -1/2
    move x0,x:(r3+$1c)
    bra join
; === 3: the envelopes' low-passes, the VCA, the pulse
ph3:
    lua (r3+$32),r2
    move x:(r2)+,y1
    move x:(r2),a
    move x:(r3+$3a),x0
    tfr x0,b
    sub a,b
    move b,x1
    mac y1,x1,a
    move a,x:(r2)+ a,y0     ;       y0 = the body's envelope, low-passed
    move x:(r2),a
    move x:(r3+$3c),x0
    tfr x0,b
    sub a,b
    move b,x1
    mac y1,x1,a
    move a,x:(r2)+
; --- the VCA: s = (wave - 0.6) e; 3 s / (2 + |s|) + 0.3 e. With S = s / 2 the gain 3 / (2 + |s|)
;     is 4 Q, Q = 0.375 / (0.5 + |S| / 2), and the output / 4 is S Q + 0.075 e
    move x:(r3+$20),a
    asr a
    move x:(r2)+,x0
    sub x0,a
    move a,x0
    mpy y0,x0,a
    move a,x1               ;       x1 = S
    abs a
    asr a
    move #$40,x0            ;       1/2
    add x0,a                ;       (and the carry is clear for the division)
    move a,x0
    move #$30,a             ;       0.375
    rep #<$e
    div x0,a
    move a0,x0              ;       Q * 2^13
    mpy x1,x0,a
    asl #$a,a,a
    move x:(r2)+,x0
    mac y0,x0,a
    move a,x:(r2)+
; --- the pulse (1 ms): the envelopes hold and the click's slope falls; after it they decay and
;     the slope rises
    move x:(r2)+,a
    tst a
    bne bpulse
    move x:(r2)+,y1
    move x:(r2),x0
    tfr x0,a
    mac -x0,y1,a
    move a,x:(r2)+
    move x:(r2)+,y1
    move x:(r2),x0
    tfr x0,a
    mac -x0,y1,a
    move a,x:(r2)+
    move x:(r2)+,y1
    move x:(r2),x0
    move x:(r3+$1),a
    sub x0,a
    move a,x1
    tfr x0,b
    mac y1,x1,b
    move b,x:(r2)+
    bra join
bpulse:
    sub #<$1,a
    move a1,x:(r3+$38)
    move x:(r3+$3e),x0
    move x:(r3+$4),y1
    tfr x0,a
    mac -x0,y1,a
    move a,x:(r3+$3e)
join:
; --- every sample: the output as the model left it
    move x:(r3+$8),b
    lua (r3+$3f),r3
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
