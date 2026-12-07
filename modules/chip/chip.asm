; Chip (G1-Mods, frame8's variant 22): a chip tune oscillator, the NES's, the Game Boy's and the
; SID's ways of making a wave, with their aliasing.
;   inputs 0 Master, 1 Shape CV        output 0 Out
;   parameters 0 Pitch, 1 Fine, 2 Mode (0-7), 3 Shape, 4 Level
; Audio rate. A slave oscillator: Master brings the master's increment (a MasterOsc's; E4's,
; 329.6 Hz, when nothing is plugged in), Pitch and Fine are a ratio to it (their routines send
; 2^((v - 64) / 12) as 8.16 and 2^((v - 64) / 1200) / 2, so the code only multiplies). Shape is
; the knob plus 4 times its CV, held to the knob's range.
; Mode 0 Pulse: a duty of 12.5, 25, 50 or 75 % (Shape in four steps: the NES's and GB's).
; Mode 1 Wave: 32 steps of 4 bits a period, from eight waves in X (Shape picks one, 16 knob
;   steps each): triangle, saw, square, sine, organ, clarinet, stairs, random.
; Mode 2 Noise: the NES's 15-bit shift register (bit 0 ^ bit 1 fed back), clocked 32 times a
;   period of the pitch; Shape 64 and up is its short mode (bit 0 ^ bit 6: loops of 93 steps,
;   the metallic tones).
; Mode 3 Tri: the NES's triangle, 32 steps of 4 bits.
; Mode 4 PWM: the SID's pulse, its width from Shape, 12 bits.
; Modes 5 and 6: the SID's combined waveforms, pulse with saw and pulse with triangle, here as
;   the 12-bit saw or triangle gated by the pulse and ANDed with itself shifted one bit (a
;   guess at the hollow sound, not reSID's measured tables).
; Mode 7 Noise23: the SID's 23-bit shift register (bit 22 ^ bit 17), clocked 16 times a period,
;   its top 8 bits the level.
; X data (100 words): [0] Pitch's ratio, [1] Fine's, [2] Mode (a whole number), [3] Shape,
; [4] Level (fractions; all written by their routines), [5] the phase (one period is the whole
; word), [6] the 15-bit register, [7] the 23-bit one (both start at 1 and step in every mode),
; [8] the increment, [9] the step 0..31, [10] Shape with its CV, [11] the short register's tap,
; then the mode, [12] the 12-bit saw, [13] the SID's pulse, [14]-[30] constants (build.py names
; them), [31] 100, [32]-[35] the four duties, [36]-[99] the eight waves, four nibbles a word.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it. r2 points into the two tables.

    move x:$0,x0            ; @in0  x0 = the master's increment
    move x:(r3),y0          ; Pitch's ratio
    mpy y0,x0,a
    asl #$6,a,a
    move a,x0
    move x:(r3+$1),y0       ; Fine's, halved
    mpy y0,x0,a
    asl a                   ; inc: one cycle = the 24-bit word
    move a,x:(r3+$8)
; --- shape + 4 cv, clamped to the knob's range
    move x:$0,y1            ; @in1  y1 = Shape CV
    move y1,a
    asl #$2,a,a
    move x:(r3+$3),x1
    add x1,a
    move x:(r3+$13),x1
    cmp x1,a
    tgt x1,a
    move x:(r3+$14),x1
    tst a
    tmi x1,a
    move a1,x:(r3+$a)
    move x:(r3+$e),x1
    cmp x1,a                ; shape >= 64: the short noise
    move x:(r3+$17),b
    move x:(r3+$1c),x1
    tge x1,b
    move b1,x:(r3+$b)
; --- phase += inc; the step 0..31; the LFSRs step when the step changes (the 23-bit one on even steps)
    move x:(r3+$8),x0
    move x:(r3+$5),a
    move a1,x1              ; the old phase
    add x0,a
    move a1,x:(r3+$5)       ; the new phase (wraps in a1)
    lsr #$13,a
    move a1,x:(r3+$9)       ; the step
    move x1,b
    lsr #$13,b
    cmp a,b
    beq gen
    move x:(r3+$6),a        ; the 15-bit LFSR
    move a1,x0
    move x:(r3+$b),y0
    move x0,b
    lsr y0,b                ; s >> tap
    move b1,x1
    eor x1,a                ; s ^ (s >> tap)
    move x:(r3+$17),x1
    and x1,a                ; the feedback bit
    lsl #$e,a               ; -> bit 14
    move x0,b
    lsr b                   ; s >> 1
    move a1,x1
    or x1,b
    move b1,x:(r3+$6)       ; the new state (15 bits)
    move x:(r3+$9),a
    and x1,a                ; (x1 = 1) odd step: the 23-bit one rests
    bne gen
    move x:(r3+$7),a        ; the 23-bit LFSR
    move a1,x0
    move x0,b
    lsr #$11,b              ; s >> 17
    move b1,x1
    lsr #$16,a              ; s >> 22
    eor x1,a
    move x:(r3+$17),x1
    and x1,a                ; bit 22 ^ bit 17
    move a1,x1
    move x0,b
    lsl b                   ; s << 1
    or x1,b
    move b1,a               ; keep 23 bits
    move x:(r3+$f),x1
    and x1,a
    move a1,x:(r3+$7)
; --- the waveform by mode: a = the signed output (full scale +-1) at `out`
gen:
    move x:(r3+$5),a
    lsr #$c,a
    move a1,x:(r3+$c)       ; the 12-bit saw
    move x:(r3+$2),a        ; Mode, 0..7
    move x:(r3+$17),x1
    tst a
    beq pulse
    cmp x1,a
    beq wave
    move x:(r3+$18),x1
    cmp x1,a
    beq noise
    move x:(r3+$19),x1
    cmp x1,a
    beq tri
    move x:(r3+$1d),x1
    cmp x1,a
    beq noise23
; --- SID pulse: high while phase >> 1 < shape (12 bits of width), for modes 4..6
    move a1,x:(r3+$b)       ; the mode, kept (the tap's word is free now)
    move x:(r3+$5),b
    lsr b
    move b1,x0
    move x0,b               ; a clean positive b: the move sign-extended the phase into b2
    move x:(r3+$a),x1
    cmp x1,b                ; (phase >> 1) - shape
    move x:(r3+$15),a
    move x:(r3+$14),x0
    tge x0,a
    move a1,x:(r3+$d)
    move x:(r3+$b),a
    move x:(r3+$1a),x1
    cmp x1,a
    bne combo
    move x:(r3+$d),a        ; mode 4: the pulse itself
    bra out12
combo:
    move x:(r3+$1b),x1
    cmp x1,a
    move x:(r3+$c),a        ; mode 5: the saw
    beq cmb
    move x:(r3+$5),a        ; mode 6: the 12-bit triangle: ((phase >> 11) & $fff) ^ (msb ? $fff : 0)
    lsr #$b,a
    move x:(r3+$15),x1
    and x1,a
    move x:(r3+$5),b
    tst b                   ; the phase's top bit
    move x:(r3+$14),b
    tmi x1,b                ; $fff in the second half (moves keep the flags)
    move b1,x1
    eor x1,a
cmb:
    move a1,x0              ; the wave, 12 bits
    move x0,b
    lsr b
    move b1,x1
    and x1,a                ; wave & (wave >> 1): the hollow combination
    move x:(r3+$d),x1
    and x1,a                ; gated by the pulse
out12:
    lsl #$c,a               ; 12 bits -> the top of the word
    move x:(r3+$10),x1
    add x1,a                ; centred: 0..$fff000 -> +-
    bra out
; --- NES pulse: duty from shape in four steps
pulse:
    move x:(r3+$a),a
    lsr #$15,a              ; 0..3
    move r3,b
    add a,b
    add #<$20,b
    move b1,r2
    move x:(r3+$5),b
    lsr b
    move b1,x0
    move x0,b               ; clean (see above)
    move x:(r2),x1          ; the threshold on phase >> 1
    cmp x1,b
    move x:(r3+$f),a
    move x:(r3+$10),x0
    tge x0,a                ; low after the threshold
    bra out
; --- GB wave: nibble i of wave w, w = shape >> 4
wave:
    move x:(r3+$a),a
    lsr #$14,a              ; w 0..7
    lsl #$3,a               ; 8 w
    move x:(r3+$9),b
    lsr #$2,b               ; i / 4
    add b,a
    move r3,b
    add a,b
    add #<$24,b
    move b1,r2
    move x:(r3+$9),a
    move x:(r3+$19),x1
    and x1,a
    lsl #$2,a               ; 4 (i & 3)
    move a1,x0
    move x:(r2),a           ; the word
    lsr x0,a
    move x:(r3+$12),x1
    and x1,a                ; the nibble
nib:
    lsl #$14,a              ; nibble << 20 
    move x:(r3+$11),x1
    sub x1,a                ; centred on 7.5
    bra out
; --- NES noise: bit 0 of the 15-bit LFSR
noise:
    move x:(r3+$6),a
    move x:(r3+$17),x1
    and x1,a
    move x:(r3+$10),b
    move x:(r3+$f),x0
    tst a
    tne x0,b
    tfr b,a
    bra out
; --- NES triangle: step i -> 15 - i (i < 16), i - 16 (i >= 16)
tri:
    move x:(r3+$9),a
    move x:(r3+$12),x1
    and x1,a                ; i & 15
    move a1,x0
    move x:(r3+$12),b
    sub x0,b                ; 15 - (i & 15)
    move x:(r3+$9),a
    move x:(r3+$1e),x1
    and x1,a                ; 0 in the first half
    tst a
    move x0,a               ; second half: i & 15 (moves keep the flags)
    teq b,a                 ; first half: 15 - (i & 15)
    bra nib
; --- SID noise: the top 8 bits of the 23-bit LFSR as a level
noise23:
    move x:(r3+$7),a
    lsr #$f,a
    move x:(r3+$16),x1
    and x1,a                ; 0..255
    lsl #$10,a
    move x:(r3+$10),x1
    add x1,a
; --- Level
out:
    move a,x0
    move x:(r3+$4),y1
    mpy x0,y1,a
    asr #$2,a,a             ; an oscillator's level: a quarter of the word
    tfr a,b
    move r3,a
    move x:(r3+$1f),x0
    add x0,a
    move a1,r3              ; r3 -> past the data
    nop                     ; the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
