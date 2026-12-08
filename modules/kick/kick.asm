; Kick (G1-Mods, frame8's variant 24): a bass drum after the TR-808's circuit, from the
; "808 bass drum model, revisited" of Mutable Instruments' Plaits (analog_bass_drum.h, Emilie
; Gillet, MIT): written again here in 24-bit fixed point. Not its sustain mode.
;   inputs 0 Trig, 1 Accent, 2 Pitch       output 0 Out
;   parameters 0 Tune, 1 Decay, 2 Tone, 3 Punch, 4 Bend, 5 Accent, 6 Level
; The model runs at 24 kHz, a quarter of the G1's rate, and a quarter of it each sample: what a
; module costs is its dearest sample, so the model's step is cut in four parts that take turns
; (ph0 to ph3), and the output goes in four equal steps from the model's last value to its new
; one. Every sample only looks at Trig, takes its turn and makes the output's step. A bass drum
; has nothing up where a quarter of the rate cuts it; the click of its strike is a little duller.
; A rising edge at Trig is noted, with what the Accent input holds then; the model's next step
; starts two pulses: one of 1 ms, whose height is a plain strike's and, on top, the Accent knob's
; share of the rest times the input (an accent only adds), and whose edges, through a diode,
; strike a resonator (a state variable filter: its band-pass output is the drum, its damping
; Decay's); and one of 6 ms that raises the pitch while it lasts, by Punch. Bend lets the drum's
; own low-pass output pull the pitch: the 808's droop. The pulse leaks a little into the output,
; more with Tone, which is a one-pole low-pass after it.
; The pitch is Tune's, moved by the Pitch input as a note is (a semitone is $8000), five octaves
; down to six up: 2^octaves is a cubic for the fraction and a table for the whole octaves.
; Everything that is linear runs at 1/16 of the model's levels (its pulse is up to 10). F is the
; frequency in Hz / 3000 (the model's f * 8 at 24 kHz), g = pi F / 8, and the damping
; r = 1 / (1 + q f) is a division of 24 steps, as are the diode's two: one in each of three
; turns. The model scales its input by 0.001 / f0, so that g * input does not depend on the
; pitch: here that product is made directly, pi / 500 * (1 + m) * the pulse, m the FM, and 1.2
; times that, which is what the model loses in level at 24 kHz.
; X data (69 words): [0] F0 (Tune), [1] q / 2^18 (Decay), [2] 2^(9 tone) / 512 and [3] the
; pulse's leak (Tone), [4] what an accent adds to the pulse's height (Accent), [5] Punch,
; [6] Bend, [7] Level (written by their routines); [8] Trig's last value, [9] a trigger waiting,
; [10] the Accent input at it, [11] whose turn it is, [12] [13] the two pulses' steps left,
; [14] the pulse's height, [15] the pulse, [16] its low-pass, [17] the pulse after the diode,
; [18] the FM pulse's low-pass, [19] the retrigger pulse, [20] m / 4, [21] the pitch F0',
; [22] g, [23] 1 - h, [24] [25] the resonator's states, [26] its low-pass output, [27] its
; band-pass output, [28] the tone filter's state, [29] the output, [30] its step; [31-56]
; constants; [57] 69; [58-68] 2^n / 64, n = -5..5.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it.

    move x:$0,y1            ; @in0  y1 = Trig
    move x:(r3+$8),a         ;       a = its last value
    move y1,x:(r3+$8)
    tst a
    bgt nohit               ;       Trig was high already
    tfr y1,a
    tst a
    ble nohit               ;       Trig is low
    move x:$0,x0            ; @in1  Accent, as it is now
    move x0,x:(r3+$a)
    move x:(r3+$21),x0
    move x0,x:(r3+$9)        ;       a trigger, for the model's next step
nohit:
    move x:(r3+$b),a           ;       whose turn
    add #<$1,a
    and #<$3,a
    move a1,x:(r3+$b)
    cmp #<$1,a
    blt ph0
    beq ph1
    cmp #<$2,a
    beq ph2
; === the fourth turn: Tone and the output's next value, a trigger waiting, the pitch
; --- Tone: a one-pole low-pass at 4 f0 2^(9 tone), over the drum and the pulse's leak
    move x:(r3+$15),x0
    move x:(r3+$2),y1
    mpy x0,y1,a
    asl #$8,a,a
    move a,y1               ;       its factor, at most 1
    move x:(r3+$11),x0
    move x:(r3+$3),y0
    mpy y0,x0,b             ;       the pulse's leak
    move x:(r3+$1b),x0
    add x0,b                ;       and bp
    move x:(r3+$1c),a
    sub a,b
    move b,x0
    mac x0,y1,a
    move a,x:(r3+$1c)
; --- the output: the model's level / 4, by Level, reached in four steps
    asl #$2,a,a
    move a,x0
    move x:(r3+$7),y1
    mpy x0,y1,a
    move x:(r3+$1d),b
    sub b,a
    asr #$2,a,a
    move a,x:(r3+$1e)
; --- a trigger waiting: both pulses start, the strike's height from the Accent input
    move x:(r3+$9),a
    tst a
    beq nopend
    clr a
    move a,x:(r3+$9)
    move x:(r3+$1f),x0       ;       1 ms of pulse
    move x0,x:(r3+$c)
    move x:(r3+$20),x0         ;       6 ms of FM pulse
    move x0,x:(r3+$d)
    move x:(r3+$a),b
    tst b
    clr b iflt
    asl #$2,b,b             ;       a full control level (1/4) is 1
    move x:(r3+$21),x0
    cmp x0,b
    tgt x0,b                ;       at most 1
    move b,x0
    move x:(r3+$4),y0           ;       the knob: what an accented strike adds
    mpy y0,x0,b
    move x:(r3+$22),y0         ;       the plain strike's height
    add y0,b
    move b,x:(r3+$e)
nopend:
; --- Pitch: F0' = F0 * 2^(octaves): the octaves * 2^16 in a word, whole ones above the fraction
    move x:$0,x0            ; @in2  Pitch
    move x:(r3+$2f),y0         ;       1/6: a semitone is 2^-8, an octave 12 of them, / 128
    mpy y0,x0,a
    move x:(r3+$30),x0
    cmp x0,a
    tlt x0,a                ;       at least -5
    move x:(r3+$31),x0
    cmp x0,a
    tgt x0,a                ;       below 6
    move a1,x1
    tfr x1,b
    asr #$10,b,b            ;       b1 = the whole octaves
    move b1,x0
    move r3,b
    add x0,b
    add #<$3f,b
    move b1,r2              ;       their entry in the table
    move x:(r3+$32),y0
    and y0,a
    asl #$7,a,a
    move a1,x0              ;       x0 = the fraction of an octave
    move x:(r3+$33),y1
    mpy x0,y1,a
    move x:(r3+$34),y1
    add y1,a
    move a,y1
    mpy x0,y1,a
    move x:(r3+$35),y1
    add y1,a
    move a,y1
    mpy x0,y1,a
    move x:(r3+$36),y1
    add y1,a                ;       2^fraction / 2
    move a,y1
    move x:(r3),x0
    mpy x0,y1,a
    move a,y1
    move x:(r2),x0          ;       2^octaves / 64
    mpy x0,y1,a
    asl #$7,a,a
    move x:(r3+$37),x0
    cmp x0,a
    tgt x0,a                ;       at most 840 Hz
    move a,x0
    move x0,x:(r3+$15)
    bra join
; === the first turn: the pulse and its diode
ph0:
; --- Q39/Q40: the pulse at its height, its last step 1 lower, then its decay (0.2 ms)
    move x:(r3+$c),a
    tst a
    beq pdecay
    sub #<$1,a
    move a1,x:(r3+$c)
    move x:(r3+$e),b           ;       the height / 16
    tst a
    bne pdone
    move #$8,x0             ;       1/16
    sub x0,b
    bra pdone
pdecay:
    move x:(r3+$f),x0
    move x:(r3+$23),y0         ;       1/4.8
    tfr x0,b
    mac -y0,x0,b
pdone:
    move b,x1               ;       x1 = the pulse
    move x1,x:(r3+$f)
; --- C40/R163/R162/D83: the pulse less its low-pass (0.1 ms), a little of itself, a diode
    move x:(r3+$10),a
    move x:(r3+$24),y0         ;       1/2.4
    tfr x1,b
    sub a,b
    move b,x0
    mac y0,x0,a
    move a,x0
    move x0,x:(r3+$10)
    tfr x1,a
    sub x0,a
    move x:(r3+$26),y1
    mac y1,x1,a             ;       v = (pulse - low-pass) + 0.044 pulse
    tst a
    bge dpos
    abs a                   ;       below 0: 0.7 * 2 v / (1 + 2 |v|) in the model's units:
    move a,x0               ;       here (1.4 |v| / 64) / (1/64 + |v| / 2), negated
    move x:(r3+$27),y0
    mpy y0,x0,a
    tfr x0,b
    asr b
    move #$2,y1             ;       1/64
    add y1,b
    move b,y0
    andi #$fe,ccr
    rep #<$18               ;       rep #24
    div y0,a
    move a0,x0
    tfr x0,a
    neg a
dpos:
    move a,x0
    move x0,x:(r3+$11)      ;       the pulse after the diode
    bra join
; === the second turn: the FM pulse, the retrigger pulse, and the pitch's two pulls
ph1:
; --- Q41/Q42: the FM pulse (6 ms); the retrigger pulse starts at its end, -0.8, and decays (50 ms)
    move x:(r3+$d),a
    tst a
    beq fdecay
    sub #<$1,a
    move a1,x:(r3+$d)
    move x:(r3+$21),y0         ;       y0 = the FM pulse, 1
    clr b
    tst a
    bne fdone
    move x:(r3+$38),b          ;       its last step: the retrigger pulse
    bra fdone
fdecay:
    clr a
    move a,y0               ;       y0 = 0
    move x:(r3+$13),x0
    move x:(r3+$25),y1         ;       1/1200
    tfr x0,b
    mac -x0,y1,b
fdone:
    move b,x:(r3+$13)
    move x:(r3+$12),a          ;       the FM pulse's low-pass (0.1 ms)
    tfr y0,b
    sub a,b
    move b,x0
    move x:(r3+$24),y0
    mac y0,x0,a
    move a,x0
    move x0,x:(r3+$12)
    move x:(r3+$2a),y0        ;       1.7 / 4
    mpy y0,x0,a
    move a,x0
    move x:(r3+$5),y1         ;       Punch
    mpy x0,y1,a
    move a,x1               ;       x1 = the attack's FM / 4
; --- Q43 and R170's leak: punch = 0.7 + diode(10 lp - 1), from the last step's low-pass
    move x:(r3+$1a),x0
    move #$50,y1            ;       10/16
    mpy x0,y1,a
    asl #$4,a,a             ;       10 lp / 16
    move #$8,x0
    sub x0,a                ;       (10 lp - 1) / 16
    tst a
    bge qpos
    abs a                   ;       below 0: 0.7 * 2 v / (1 + 2 |v|) in the model's units:
    move a,x0               ;       here (1.4 |v| / 64) / (1/64 + |v| / 2), negated
    move x:(r3+$27),y0
    mpy y0,x0,a
    tfr x0,b
    asr b
    move #$2,y1             ;       1/64
    add y1,b
    move b,y0
    andi #$fe,ccr
    rep #<$18               ;       rep #24
    div y0,a
    move a0,x0
    tfr x0,a
    neg a
qpos:
    move x:(r3+$28),x0       ;       0.7 / 16
    add x0,a                ;       punch / 16
    move a,x0
    move x:(r3+$29),y0       ;       16 * 0.08 / 4
    mpy y0,x0,a
    move a,x0
    move x:(r3+$6),y1         ;       Bend
    mpy x0,y1,a             ;       the drum's own FM / 4
    add x1,a
    move a,x0
    move x0,x:(r3+$14)          ;       m / 4
    bra join
; === the third turn: the resonator
ph2:
; --- Q43/R165: F = F0' (1 + m); g = pi F / 8, r = 1 / (1 + q f), 1 - h = e - e^2, e = r g + g^2
    move x:(r3+$14),x0
    move x:(r3+$15),y1
    mpy x0,y1,a
    asl #$2,a,a
    add y1,a
    move a,y1               ;       y1 = F
    move x:(r3+$2d),x1
    mpy y1,x1,a
    asr a
    move a,x0
    move x0,x:(r3+$16)          ;       g
    move x:(r3+$1),x0
    mpy x0,y1,a
    asl #$2,a,a
    move x:(r3+$2c),x0        ;       2^-12
    add x0,a                ;       (1 + q f) / 4096
    move a,y0
    tfr x0,a
    andi #$fe,ccr
    rep #<$18
    div y0,a
    move a0,x1              ;       x1 = r
    move x:(r3+$16),y0          ;       y0 = g
    mpy x1,y0,a
    mac y0,y0,a
    move a,x0               ;       e
    tfr x0,a
    mac -x0,x0,a
    move a,x0
    move x0,x:(r3+$17)          ;       1 - h
; --- the filter: hp = (in - (r + g) s1 - s2) h, bp = s1 + g hp, s1 = bp + g hp,
;     lp = s2 + g bp, s2 = lp + g bp. g hp is made of two parts: the states', and the input's,
;     g in h = 1.2 pi / 500 (1 + m) (the pulse - 0.2 retrigger) h
    move x:(r3+$18),x0
    mpy -x1,x0,a            ;       - r s1
    mac -y0,x0,a            ;       - g s1
    move x:(r3+$19),b
    sub b,a                 ;       - s2
    move a,y1
    move x:(r3+$17),x1
    mac -y1,x1,a            ;       times h
    move a,y1
    mpy y1,y0,a             ;       the states' part of g hp
    move x:(r3+$11),b
    move x:(r3+$2b),x0
    move x:(r3+$13),y1
    mac -x0,y1,b            ;       the pulse - 0.2 retrigger
    move b,x0
    move x:(r3+$2e),y1          ;       32 * 1.2 pi / 500
    mpy x0,y1,b
    move b,x0
    move x:(r3+$14),y1
    mpy x0,y1,b
    asl #$2,b,b
    add x0,b                ;       times 1 + m
    move b,x0
    mac -x1,x0,b            ;       times h
    asr #$5,b,b
    add b,a                 ;       g hp
    move x:(r3+$18),b
    add a,b                 ;       b = bp
    add b,a
    move a,x:(r3+$18)
    move b,x0
    move x0,x:(r3+$1b)         ;       bp, kept for Tone
    mpy y0,x0,a             ;       g bp
    move x:(r3+$19),b
    add a,b                 ;       lp
    move b,x:(r3+$1a)
    add a,b                 ;       s2 = lp + g bp
    move b,x:(r3+$19)
join:
; --- every sample: the output a step nearer the model's last value
    move x:(r3+$1d),b
    move x:(r3+$1e),x0
    add x0,b
    move b,x:(r3+$1d)
    move r3,a
    move x:(r3+$39),x0
    add x0,a
    move a1,r3              ;       r3 -> past the data
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
