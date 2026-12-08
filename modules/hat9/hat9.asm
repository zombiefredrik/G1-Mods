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
;   E  the phase moves by a step; when it passes half, the next sample: from the word being
;      played, or the next word, or the end; the next level every 256; and the pulse's value,
;      the sample by level, envelope and Level, for Bright's count of samples
;   T  Trig (looked at here: a trigger must last two samples): a strike picks the closed or the
;      open recording by the Open input, sets the pointers, the rate and the envelope, higher
;      with the Accent input by the Accent knob's share; else the level and the envelope move.
; Every sample the pulse is the output while its count lasts, and nothing after: a short pulse
; keeps what a low rate folds over, which is a hat's top (held values lose it).
; The samples and the levels lie after these words; a pointer is the word's own address.
; X data (34 words, then the bank):
; [0] whose turn it was, [1] 1, [2] 0.4 of the Accent knob, [3] 0.6: a plain strike,
; [4] the playing rate (Tune), [5] the closed hat's decay a turn (Decay),
; [6] the open one's (Open), [7] the pulse's length in samples (Bright), [8] Level, [9] 256,
; [10] the words of all this data, [11] where the next word of samples is, [12] the words left,
; [13] where the next level is, [14] the word being played, [15] the samples to the next level,
; [16] the pulse's value, [17] the pulse's samples left,
; [18] the closed hat: its samples' place,, [19] their words,, [20] its levels' place,,
; [21] its rate, [22] the open hat: the same, [23] four, [24] words, [25] again,
; [26] Trig's last value, [27] the level to go to, [28] the level, [29] the decay in use,
; [30] the envelope of ours, [31] the phase's step a turn,
; [32] the phase, half a stored sample's time, [33] the samples left in the word.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it.

    move x:(r3),x0            ;       whose turn it was
    tfr x0,a
    add #<$1,a
    and #<$1,a
    move a1,x:(r3)
    tst a
    beq turne
; === T: a strike, or the level and the envelope
    lua (r3+$1a),r2
    move x:$0,y1            ; @in0  y1 = Trig
    move x:(r2),a          ;       a = its last value
    move y1,x:(r2)+
    tst a
    bgt nohit               ;       Trig was high already
    tfr y1,a
    tst a
    ble nohit               ;       Trig is low
; --- the strike: the envelope at 0.6 + 0.4 accent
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
    move b,x:(r3+$1e)
; --- the recording: the open one if the Open input is high
    move x:$0,x0            ; @in2  Open
    tfr x0,a
    lua (r3+$12),r2
    move x:(r3+$5),x0
    tst a
    ble sset
    lua (r3+$16),r2
    move x:(r3+$6),x0
sset:
    move x0,x:(r3+$1d)
    move r3,a
    move x:(r2)+,x0         ;       where its samples are, from r3
    add x0,a
    move a1,x:(r3+$b)
    move x:(r2)+,x0         ;       how many words
    move x0,x:(r3+$c)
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
    move a,x:(r3+$1f)
    move x0,x:(r3+$20)         ;       the first sample at the next turn
    move x:(r1)+,x0         ;       the first level, at once
    move x0,x:(r3+$1c)
    move x0,x:(r3+$1b)
    move r1,a
    move a1,x:(r3+$d)
    move x:(r3+$9),x0
    move x0,x:(r3+$f)
    clr a
    move a,x:(r3+$21)
    bra join
; --- the level through its low-pass, the envelope of ours a step down
nohit:
    move x:(r2)+,a
    move x:(r2),b
    sub b,a
    asr #$9,a,a
    add a,b
    move b,x:(r2)+
    move x:(r2)+,y0
    move x:(r2),x0
    tfr x0,a
    mac -y0,x0,a
    move a,x:(r2)+
    bra join
; === E: the phase, and a sample when it passes half
turne:
    lua (r3+$1f),r2
    move x:(r2)+,x0
    move x:(r2),a
    add x0,a
    move #$40,y0
    cmp y0,a
    sub y0,a ifge
    move a,x:(r2)+
    blt join                ;       no new sample yet
    move x:(r2)+,a
    tst a
    bne have
    move x:(r3+$c),a           ;       the word is played: the next one, or the end
    tst a
    beq stop
    sub #<$1,a
    move a1,x:(r3+$c)
    move x:(r3+$b),a
    move a1,r1
    clr a
    add #<$c,a              ;       twelve samples a word
    move x:(r1)+,x0
    move x0,x:(r3+$e)
    move r1,b
    move b1,x:(r3+$b)
have:
    sub #<$1,a
    move a1,x:(r3+$21)
    move x:(r3+$e),b             ;       the sample: the word's top two bits, plus a quarter
    tfr b,a
    move #$c0,x0
    and x0,a
    move #$20,x0
    add x0,a
    move a,x1               ;       x1 = -0.75, -0.25, 0.25 or 0.75
    asl #$2,b,b
    move b1,x:(r3+$e)            ;       and the word moves up
    move x:(r3+$f),a           ;       a level every 256 samples
    sub #<$1,a
    bgt lkeep
    move x:(r3+$d),a
    move a1,r1
    move x:(r3+$9),a
    move x:(r1)+,x0
    move x0,x:(r3+$1b)
    move r1,b
    move b1,x:(r3+$d)
lkeep:
    move a1,x:(r3+$f)
    move x:(r3+$1c),y0           ;       the pulse: the sample by the level, the envelope and Level, / 2
    mpy x1,y0,a
    asr a
    move a,x0
    move x:(r3+$1e),y0
    mpy y0,x0,a
    move a,x0
    move x:(r3+$8),y0
    mpy y0,x0,a
    move a,x:(r3+$10)
    move x:(r3+$7),x0
    move x0,x:(r3+$11)
    bra join
stop:
    clr a
    move a,x:(r3+$10)
    move a,x:(r3+$11)
join:
; --- every sample: the pulse while its count lasts
    move x:(r3+$10),b
    move x:(r3+$11),a
    sub #<$1,a
    clr b iflt
    clr a iflt
    move a1,x:(r3+$11)
    move r3,a
    move x:(r3+$a),x0
    add x0,a
    move a1,r3
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
