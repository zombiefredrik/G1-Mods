; Hat9 (G1-Mods, frame8's variant 29): two short recordings, a closed and an open hi-hat, kept in
; the module's own X data as samples of two bits and played back as pulses: what the TR-909
; does with its hi-hat ROM, with less. The recordings are whatever bank the build was given
; (modules/hat9/bank.json: this repository's is made of Hat8).
;   inputs 0 Trig, 1 Accent, 2 Open        output 0 Out
;   parameters 0 Tune, 1 Decay, 2 Open, 3 Bright, 4 Accent, 5 Level
; A sample is two bits, twelve a word, the first in the word's top: 10, 11, 00, 01 are -0.75,
; -0.25, 0.25, 0.75. A recording was made flat before it was cut to two bits; its level over
; time is a word every 256 samples, which the player follows through a low-pass, and on top of
; it an envelope of ours falls as Decay (closed) or Open (open) says. A recording has its own
; rate (the closed one's is 16 kHz, the open one's 12 kHz in the bank made here); Tune scales it.
; Two turns take the samples in pairs:
;   E  the phase moves by a step; when it passes half, the next sample of the word being played
;      (none: the end); and the pulse's value, the sample by level, envelope and Level, for
;      Bright's count of samples
;   T  Trig (looked at here: a trigger must last two samples): a strike sets the envelope, higher
;      with the Accent input by the Accent knob's share, and picks the closed or the open
;      recording by the Open input; the turn after sets its pointers and rate; else one thing:
;      the next word of samples if the last is played, or the next level if one is due (every
;      256 samples), or the level and the envelope move.
; The dearest sample is what a module is charged, so what need not happen at once is put off
; a turn, and turn T does one thing at a time.
; Every sample the pulse is the output while its count lasts, and nothing after: a short pulse
; keeps what a low rate folds over, which is a hat's top (held values lose it).
; The samples and the levels lie after these words; a pointer is the word's own address.
; X data (36 words, then the bank):
; [0] whose turn it was, [1] 1, [2] 0.4 of the Accent knob, [3] 0.6: a plain strike,
; [4] the playing rate (Tune), [5] the closed hat's decay a turn (Decay),
; [6] the open one's (Open), [7] 256, [8] the words of all this data,
; [9] where the next word of samples is, [10] the words left, [11] where the next level is,
; [12] the closed hat: its samples' place,, [13] their words,, [14] its levels' place,,
; [15] its rate, [16] the open hat: the same, [17] four, [18] words, [19] again,
; [20] a strike's recording, to be set up, [21] Trig's last value, [22] a level is due,
; [23] the level to go to, [24] the decay in use, [25] the phase's step a turn,
; [26] the phase, half a stored sample's time, [27] the samples left in the word,
; [28] the word being played, [29] the samples to the next level, [30] the level,
; [31] the envelope of ours, [32] Level, [33] the pulse's length in samples (Bright),
; [34] the pulse's value, [35] the pulse's samples left.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it.

    move x:(r3),x0            ;       whose turn it was
    tfr x0,a
    add #<$1,a
    and #<$1,a
    move a1,x:(r3)
    tst a
    beq turne
; === T: a strike, its recording a turn later, or the level and the envelope
    lua (r3+$14),r2
    move x:(r2)+,a
    tst a
    bne load                ;       a strike's recording waits
    move x:$0,y1            ; @in0  y1 = Trig
    move x:(r2),a          ;       a = its last value
    move y1,x:(r2)+
    tst a
    bgt nohit               ;       Trig was high already
    tfr y1,a
    tst a
    ble nohit               ;       Trig is low
; --- the strike: the envelope at 0.6 + 0.4 accent; what was playing stops
    move x:$0,x0            ; @in1  Accent, as it is now
    tfr x0,b
    tst b
    clr b iflt
    asl #$2,b,b             ;       a full control level (1/4) is 1
    move x:(r3+$1),x0
    cmp x0,b
    tgt x0,b                ;       at most 1
    move b,x0
    move x:(r3+$2),y0             ;       the knob: what an accented strike adds
    mpy y0,x0,b
    move x:(r3+$3),y0           ;       the plain strike
    add y0,b
    move b,x:(r3+$1f)
    move x:$0,x0            ; @in2  Open
    tfr x0,a
    lua (r3+$c),r2          ;       the closed recording
    move x:(r3+$5),x0
    tst a
    ble sset
    lua (r3+$10),r2          ;       the open one if the Open input is high
    move x:(r3+$6),x0
sset:
    move x0,x:(r3+$18)
    move r2,a
    move a1,x:(r3+$14)
    clr a
    move a,x:(r3+$a)
    move a,x:(r3+$1b)
    bra join
; --- one thing a turn: the next word of samples when the last is played, or the next level when
;     one is due, or the level through its low-pass and the envelope of ours a step down
nohit:
    move x:(r3+$1b),a
    tst a
    bne level
    move x:(r3+$a),a
    tst a
    beq level               ;       the recording is at its end
    sub #<$1,a
    move a1,x:(r3+$a)
    move x:(r3+$9),a
    move a1,r1
    clr a
    add #<$c,a              ;       twelve samples a word
    move x:(r1)+,x0
    move x0,x:(r3+$1c)
    move a1,x:(r3+$1b)
    move r1,b
    move b1,x:(r3+$9)
    bra join
level:
    move x:(r2)+,a
    tst a
    beq smooth
    clr a
    move a,x:(r3+$16)
    move x:(r3+$b),a
    move a1,r1
    move x:(r3+$18),y0
    move x:(r1)+,x0
    move x0,x:(r3+$17)
    move r1,b
    move b1,x:(r3+$b)
    bra join
smooth:
    move x:(r2)+,a
    move x:(r3+$1e),b
    sub b,a
    asr #$9,a,a
    add a,b
    move b,x:(r3+$1e)
    move x:(r2)+,y0
    move x:(r3+$1f),x0
    tfr x0,a
    mac -y0,x0,a
    move a,x:(r3+$1f)
    bra join
; --- the recording a strike picked: its samples, its levels, its rate by Tune
load:
    move a1,r2
    clr b
    move b,x:(r3+$14)
    move r3,a
    move x:(r2)+,x0         ;       where its samples are, from r3
    add x0,a
    move a1,x:(r3+$9)
    move x:(r2)+,x0         ;       how many words
    move x0,x:(r3+$a)
    move r3,a
    move x:(r2)+,x0         ;       where its levels are
    add x0,a
    move a1,r1
    move x:(r2)+,y0         ;       its rate
    move x:(r3+$4),x0
    mpy y0,x0,a
    asl #$2,a,a
    move #$3f,x0            ;       at most 0.49: a sample a turn
    cmp x0,a
    tgt x0,a
    move a,x:(r3+$19)
    move x0,x:(r3+$1a)         ;       the first sample at the next turn
    move x:(r1)+,x0         ;       the first level, at once
    move x0,x:(r3+$1e)
    move x0,x:(r3+$17)
    move r1,a
    move a1,x:(r3+$b)
    move x:(r3+$7),x0
    move x0,x:(r3+$1d)
    clr a
    move a,x:(r3+$16)
    bra join
; === E: the phase, and a sample when it passes half
turne:
    lua (r3+$19),r2
    move x:(r2)+,x0
    move x:(r2),a
    add x0,a
    move #$40,y0
    cmp y0,a
    sub y0,a ifge
    move a,x:(r2)+
    blt join                ;       no new sample yet
    move x:(r2),a
    tst a
    beq stop                ;       no sample: the end, or a turn before the first word
    sub #<$1,a
    move a1,x:(r2)+
    move x:(r2),b            ;       the sample: the word's top two bits, plus a quarter
    tfr b,a
    move #$c0,x0
    and x0,a
    move #$20,x0
    add x0,a
    move a,x1               ;       x1 = -0.75, -0.25, 0.25 or 0.75
    asl #$2,b,b
    move b1,x:(r2)+           ;       and the word moves up
    move x:(r2),a          ;       a level every 256 samples: turn T fetches it
    sub #<$1,a
    bgt lkeep
    move x:(r3+$1),x0
    move x0,x:(r3+$16)
    move x:(r3+$7),a
lkeep:
    move a1,x:(r2)+
    move x:(r2)+,y0          ;       the pulse: the sample by the level, the envelope and Level, / 2
    mpy x1,y0,a x:(r2)+,y0
    asr a
    move a,x0
    mpy y0,x0,a x:(r2)+,y0
    move a,x0
    mpy y0,x0,a x:(r2)+,x0
    move a,x:(r2)+
    move x0,x:(r2)+
    bra join
stop:
    clr a
    move a,x:(r3+$22)
    move a,x:(r3+$23)
join:
; --- every sample: the pulse while its count lasts
    move x:(r3+$22),b
    move x:(r3+$23),a
    sub #<$1,a
    clr b iflt
    clr a iflt
    move a1,x:(r3+$23)
    move r3,a
    move x:(r3+$8),x0
    add x0,a
    move a1,r3
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
