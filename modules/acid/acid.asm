; Acid (G1-Mods, frame8's variant 19): the TB-303's filter, after Open303's TeeBeeFilter in its TB_303
; mode (Robin Schmidt, MIT; after mystran & kunn).
;   inputs 0 CV, 1 In        output 0 Out
;   parameters 0 Cutoff, 1 Reso, 2 KBT, 3 Drive
; Audio rate. Four coupled leaky integrators with a 150 Hz one-pole highpass in the feedback path,
; run at the G1's 96 kHz; the cutoff and the resonance become the ladder's b0, k and g by the fits
; of Open303's calculateCoefficientsApprox4, worked out every sample. Cutoff: 100 Hz .. 20 kHz
; (7.64 octaves). Reso: r = 0 .. 1.4 along the 303's skew (Open303's 100 % is r = 1 and does not
; self-oscillate; the top of this knob does). KBT: how much of CV reaches the cutoff (a pitch CV,
; one semitone = $8000; KBT 127: an octave an octave). Drive: the input's gain, 1 .. 8, into the
; cubic soft clip at the ladder's input, which also keeps the self-oscillation on the rails.
; Per sample:  t = k r y4 ;  hp = HP150(t) ;  y0 = clip(Drive In - hp) ;
;   y1 += 2 b0 (y0 - y1 + y2) ; y2 += b0 (y1 - 2 y2 + y3) ; y3 += b0 (y2 - 2 y3 + y4) ;
;   y4 += b0 (y3 - 2 y4) ;  out = g y4,  g = (1 + r (k/17 - 1)) (1 + r).
; Every word is a fraction: e/8 the octaves above 100 Hz over 8, fx = f / (fs sqrt 2) (at most
; 0.147), b0 = (n0 + n1 fx) / (1 + d1 fx + d2 fx^2) with both over 8 (one 24-step div), k over
; 128 as a polynomial of the fifth order in u = 4 fx, r over 2, g over 32.
; X data (49 words): [0] Cutoff, [1] Reso, [2] KBT, [3] Drive (fractions, written by their
; routines), [4]-[7] y1..y4, [8] the highpass's output, [9] its last input, [10] b0, [11] k/128,
; [12] r/2, [13] g/32, [14] the octave's shift, [15] and [16] words to use, [17]-[47] the
; constants (build.py names them), [48] 49.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it (there is no branch).

; --- cutoff: e/8 = cut KCUT + cv kbt 8/3 (cv: 1/4 word = 64 semitones), clamped to 0 .. 7.644 octaves
    move x:$0,y1            ; @in0  y1 = CV
    move x:(r3+$2),x1
    mpy y1,x1,a             ; cv kbt
    move a,x0
    move x:(r3+$12),y1
    mpy x0,y1,a
    asl #$2,a,a             ; cv kbt 8/3 = octaves / 8
    move x:(r3),x0
    move x:(r3+$19),y1
    mac x0,y1,a             ; + the knob
    move x:(r3+$17),x0
    move x:(r3+$18),x1
    tst a
    tmi x0,a                ; floor: 100 Hz
    cmp x1,a
    tgt x1,a                ; cap: 20 kHz
    move a,x0               ; e/8 word = e 2^20
    asr #$14,a,a            ; o = floor(e)
    add #<$1,a
    move a1,x:(r3+$e)       ; o + 1
    move x0,a
    move x:(r3+$16),x1
    and x1,a
    lsl #$3,a               ; f = frac(e) as a fraction
    move a1,x0
    move x:(r3+$15),y1
    mpy x0,y1,b
    move x:(r3+$14),x1
    add x1,b
    move b,y1
    mpy x0,y1,b
    move x:(r3+$13),x1
    add x1,b
    move b,y1
    mpy x0,y1,b             ; 2^f - 1
    asr b
    move x:(r3+$11),x1
    add x1,b                ; 2^(f - 1)
    move b,y0
    move x:(r3+$1a),x0
    mpy y0,x0,a             ; KFX 2^(f - 1)
    move x:(r3+$e),x1
    asl x1,a,a              ; fx = KFX 2^e
    move a,x0               ; x0 = fx
    move x0,x:(r3+$10)      ; fx parked
; --- b0 = (n0 + n1 fx) / (1 + d1 fx + d2 fx^2), numerator and denominator over 8
    move x:(r3+$1c),y1
    mpy x0,y1,a
    move x:(r3+$1b),x1
    add x1,a                ; num/8
    move a,x:(r3+$f)
    mpy x0,x0,b             ; fx^2
    move b,x1
    move x:(r3+$1f),y1
    mpy y1,x1,b             ; d2/8 fx^2
    move x0,a
    asl a
    move a,x1               ; 2 fx
    move x:(r3+$1e),y1
    mac y1,x1,b             ; + d1/16 (2 fx)
    move x:(r3+$1d),x1
    add x1,b                ; den/8
    move b,x0
    move x:(r3+$f),a        ; num/8 < den/8, both positive
    andi #$fe,ccr
    rep #<$18               ; rep #24 (not in the assembler's table)
    div x0,a
    move a0,x1              ; b0 (< 0.32: the quotient's top bit is clear)
    move x1,x:(r3+$a)
; --- k/128 = polynomial in u = 4 fx (Open303's k fit over 128)
    move x:(r3+$10),a
    asl #$2,a,a
    move a,x0               ; u
    move x:(r3+$25),y1
    mpy x0,y1,b
    move x:(r3+$24),x1
    add x1,b
    move b,y1
    mpy x0,y1,b
    move x:(r3+$23),x1
    add x1,b
    move b,y1
    mpy x0,y1,b
    move x:(r3+$22),x1
    add x1,b
    move b,y1
    mpy x0,y1,b
    move x:(r3+$21),x1
    add x1,b
    move b,y1
    mpy x0,y1,b
    move x:(r3+$20),x1
    add x1,b                ; k/128
    move b,x:(r3+$b)
; --- r/2: r/8 = v (c1 + v (c2 + v c3)), v = Reso: 0.175 times the cubic fit of the resonance's skew
; (1 - e^-3v) / (1 - e^-3), so r runs 0 .. 1.4
    move x:(r3+$1),x0       ; v
    move x:(r3+$28),y1
    mpy x0,y1,b
    move x:(r3+$27),x1
    add x1,b
    move b,y1
    mpy x0,y1,b
    move x:(r3+$26),x1
    add x1,b
    move b,y1
    mpy x0,y1,b             ; r/8
    asl #$2,b,b             ; r/2
    move b,x:(r3+$c)
; --- g/32 = (g1/8) ((1 + r)/4), g1 = 1 + r (k/17 - 1)
    move x:(r3+$b),x0
    move x:(r3+$29),y1
    mpy x0,y1,a
    asl a                   ; k/17 / 4
    move x:(r3+$2a),x1
    sub x1,a                ; (k/17 - 1)/4
    move a,x1
    move x:(r3+$c),y1       ; r/2
    mpy y1,x1,a             ; r (k/17 - 1)/8
    move x:(r3+$2b),x1
    add x1,a                ; g1/8
    move a,x0
    move y1,a
    asr a                   ; r/4
    move x:(r3+$2a),x1
    add x1,a                ; (1 + r)/4
    move a,y1
    mpy x0,y1,a             ; g/32
    move a,x:(r3+$d)
; --- feedback: t = k r y4 / 256 through the 150 Hz highpass, then y0 = drive in - 256 hp
    move x:(r3+$b),x0       ; k/128
    move x:(r3+$c),y1       ; r/2
    mpy x0,y1,a             ; k r / 256
    move a,x0
    move x:(r3+$7),y1       ; y4
    mpy x0,y1,a             ; t = k r y4 / 256
    move a,x0
    move x:(r3+$9),x1       ; the previous t
    move x0,x:(r3+$9)
    move a,b
    sub x1,b                ; t - t[-1]
    move b,x1
    move x:(r3+$2c),y1
    mpy y1,x1,a             ; (1 + x)/2 (t - t[-1])
    move x:(r3+$8),x1       ; hp y
    move x:(r3+$2d),y1
    mac y1,x1,a             ; + x hp y
    move a,x:(r3+$8)
    asl #$8,a,a             ; 256 hp = the feedback (56 bits: it may pass 1)
    move x:$0,x0            ; @in1  x0 = In
    move x:(r3+$3),y1
    mpy x0,y1,b             ; in drive
    move b,x1
    move x:(r3+$2e),y1
    mpy y1,x1,b             ; in drive 7/8
    asl #$3,b,b             ; in 7 drive
    add x0,b                ; in (1 + 7 drive)
    sub a,b                 ; y0 = drive in - feedback
    move b,x0               ; clipped to +-1 on the way into the register
    mpy x0,x0,a
    move a,y1
    mpy x0,y1,a             ; y0^3
    move a,x1
    move x:(r3+$2f),y1
    mpy y1,x1,a
    move x0,b
    sub a,b                 ; y0 - y0^3/3: the soft clip (2/3 at the rails)
    move b,x0               ; x0 = y0
; --- the ladder (Open303 TB_303, each stage uses the one before it already updated)
    move x:(r3+$a),y1       ; b0
    move x:(r3+$4),a        ; y1
    move x:(r3+$5),x1       ; y2
    move x0,b
    sub a,b
    add x1,b                ; y0 - y1 + y2
    move b,x1
    mpy y1,x1,b
    asl b                   ; 2 b0 (...)
    add a,b                 ; y1'
    move b,x:(r3+$4)
    move b,x0
    move x:(r3+$5),a        ; y2
    move x:(r3+$6),x1       ; y3
    move x0,b
    sub a,b
    sub a,b
    add x1,b                ; y1 - 2 y2 + y3
    move b,x1
    mpy y1,x1,b
    add a,b                 ; y2'
    move b,x:(r3+$5)
    move b,x0
    move x:(r3+$6),a        ; y3
    move x:(r3+$7),x1       ; y4
    move x0,b
    sub a,b
    sub a,b
    add x1,b                ; y2 - 2 y3 + y4
    move b,x1
    mpy y1,x1,b
    add a,b                 ; y3'
    move b,x:(r3+$6)
    move b,x0
    move x:(r3+$7),a        ; y4
    move x0,b
    sub a,b
    sub a,b                 ; y3 - 2 y4
    move b,x1
    mpy y1,x1,b
    add a,b                 ; y4'
    move b,x:(r3+$7)
    move b,x0
; --- out = g y4 = (g/32 y4) << 5
    move x:(r3+$d),y1
    mpy x0,y1,a
    asl #$5,a,a
    tfr a,b
    move r3,a
    move x:(r3+$30),x0
    add x0,a
    move a1,r3              ; r3 -> past the data
    nop                     ; the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
