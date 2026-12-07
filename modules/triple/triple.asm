; Triple (G1-Mods, frame8's variant 21): three oscillators of one shape at three pitches, after
; Braids' TRIPLE SAW, SQUARE, TRIANGLE and SINE (Mutable Instruments, MIT).
;   inputs 0 Master, 1 Int2 CV, 2 Int3 CV        output 0 Out
;   parameters 0 Pitch, 1 Fine, 2 Shape (0 saw, 1 square, 2 triangle, 3 sine), 3 Int2, 4 Int3,
;   5 Level, 6 Clean (0 or 1)
; Audio rate. A slave oscillator: Master brings the master's increment (a MasterOsc's; E4's,
; 329.6 Hz, when nothing is plugged in). Oscillator 1 is at Pitch and Fine, 2 and 3 that plus an
; interval each from Braids' table: 65 steps from two octaves down to two up, in semitones with
; small detunes around the unison (Int 64; two knob steps a table entry, in between by a straight
; line; the CVs add, 4 times). The three are mixed 4/8 + 5/8 + 5/8 and clipped (saw, square) or
; 21/64 each (triangle, sine), times Level, at an oscillator's level.
; The pitches add as octaves, so each increment is M 2^e on the DSP: e's whole part a shift, its
; fraction by a cubic for 2^f - 1.
; Clean: saw and square are band-limited by a differentiated parabola (the square is saw(u) -
; saw(u + 1), both parabolas before the one differentiation): the difference of u^2 from the
; sample before, divided by 4 inc (16 steps), doubled. Triangle and sine are as they are.
; X data (113 words): [0] Pitch, [1] Fine (fractions), [2] Shape (a whole number), [3] Int2,
; [4] Int3, [5] Level (fractions), [6] Clean (written by their routines), [7]-[9] the three
; phases (a third of a period apart), [10]-[15] each oscillator's last parabola (48 bits), [16]
; e/16, [17]-[19] the three increments, [20] the master's word, [21]-[23] the three waves, [24]
; a word to use, [25]-[38] constants (build.py names them), [39] 113, [40]-[47] the mix's two
; weights for each shape, [48]-[112] the intervals as e/16.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it. r2 points into the two tables.

    move x:$0,x0            ; @in0  x0 = the master's increment, four times
    move x0,x:(r3+$14)
; --- e/16 = (Pitch - 64) / 12 + (Fine - 64) / 1200 octaves, as a word
    move x:(r3),a
    move x:(r3+$19),x1
    sub x1,a
    move a,x0
    move x:(r3+$1a),y1
    mpy x0,y1,a
    move x:(r3+$1),b
    sub x1,b
    move b,x0
    move x:(r3+$1b),y1
    mac x0,y1,a
    move a,x:(r3+$10)
    move a,x0
    asr #$13,a,a            ; floor(e) = o
    move x:(r3+$26),x1
    add x1,a
    move a1,x:(r3+$18)      ; o + 8: the shift count
    move x0,a
    move x:(r3+$1f),x1
    and x1,a
    lsl #$4,a               ; f
    move a1,x0
    move x:(r3+$1e),y1
    mpy x0,y1,b
    move x:(r3+$1d),x1
    add x1,b
    move b,y1
    mpy x0,y1,b
    move x:(r3+$1c),x1
    add x1,b
    move b,y1
    mpy x0,y1,b             ; 2^f - 1
    asr b
    move x:(r3+$19),x1
    add x1,b
    move b,y0               ; r = 2^(f - 1)
    move x:(r3+$14),x0      ; the master (4 x increment)
    mpy y0,x0,a
    move x:(r3+$18),x1
    asl x1,a,a
    asr #$8,a,a             ; inc
    move a,x:(r3+$11)
; --- osc 1 and 2: w = clamp(int + 4 cv), idx = w >> 17, frac = (w & $1ffff) << 6, d = T[idx] + frac (T[idx+1] - T[idx])
    move x:$0,y1            ; @in1  y1 = Int2 CV
    move x:(r3+$25),x1
    move y1,b
    asl #$2,b,b
    tst b
    tmi x1,b
    move x:(r3+$3),a
    add b,a
    move x:(r3+$20),x1
    cmp x1,a
    tgt x1,a
    move a,x0               ; w
    lsr #$11,a              ; idx
    move r3,b
    add a,b
    add #<$30,b
    move b1,r2
    move x0,a
    move x:(r3+$24),x1
    and x1,a
    lsl #$6,a
    move a1,y0              ; frac
    move x:(r2)+,a          ; T[idx]
    move x:(r2),b           ; T[idx + 1]
    sub a,b
    move b,x1
    mpy x1,y0,b
    add a,b                 ; d
    move x:(r3+$10),a
    add b,a                 ; e + d
    move a,x0
    asr #$13,a,a            ; floor(e) = o
    move x:(r3+$26),x1
    add x1,a
    move a1,x:(r3+$18)      ; o + 8: the shift count
    move x0,a
    move x:(r3+$1f),x1
    and x1,a
    lsl #$4,a               ; f
    move a1,x0
    move x:(r3+$1e),y1
    mpy x0,y1,b
    move x:(r3+$1d),x1
    add x1,b
    move b,y1
    mpy x0,y1,b
    move x:(r3+$1c),x1
    add x1,b
    move b,y1
    mpy x0,y1,b             ; 2^f - 1
    asr b
    move x:(r3+$19),x1
    add x1,b
    move b,y0               ; r = 2^(f - 1)
    move x:(r3+$14),x0      ; the master (4 x increment)
    mpy y0,x0,a
    move x:(r3+$18),x1
    asl x1,a,a
    asr #$8,a,a             ; inc
    move a,x:(r3+$12)
    move x:$0,y0            ; @in2  y0 = Int3 CV
    move x:(r3+$25),x1
    move y0,b
    asl #$2,b,b
    tst b
    tmi x1,b
    move x:(r3+$4),a
    add b,a
    move x:(r3+$20),x1
    cmp x1,a
    tgt x1,a
    move a,x0
    lsr #$11,a
    move r3,b
    add a,b
    add #<$30,b
    move b1,r2
    move x0,a
    move x:(r3+$24),x1
    and x1,a
    lsl #$6,a
    move a1,y0
    move x:(r2)+,a
    move x:(r2),b
    sub a,b
    move b,x1
    mpy x1,y0,b
    add a,b
    move x:(r3+$10),a
    add b,a
    move a,x0
    asr #$13,a,a            ; floor(e) = o
    move x:(r3+$26),x1
    add x1,a
    move a1,x:(r3+$18)      ; o + 8: the shift count
    move x0,a
    move x:(r3+$1f),x1
    and x1,a
    lsl #$4,a               ; f
    move a1,x0
    move x:(r3+$1e),y1
    mpy x0,y1,b
    move x:(r3+$1d),x1
    add x1,b
    move b,y1
    mpy x0,y1,b
    move x:(r3+$1c),x1
    add x1,b
    move b,y1
    mpy x0,y1,b             ; 2^f - 1
    asr b
    move x:(r3+$19),x1
    add x1,b
    move b,y0               ; r = 2^(f - 1)
    move x:(r3+$14),x0      ; the master (4 x increment)
    mpy y0,x0,a
    move x:(r3+$18),x1
    asl x1,a,a
    asr #$8,a,a             ; inc
    move a,x:(r3+$13)
; --- the three oscillators, one after the other: the same code three times
    move x:(r3+$11),x1
    move x:(r3+$7),a
    add x1,a                ; phase += inc (wraps in a1)
    move a1,x:(r3+$7)
    move a1,x0              ; u, the signed phase
    move x:(r3+$2),a
    move x:(r3+$22),b
    cmp b,a
    bge sm0                 ; triangle / sine
    tst a
    bne sq0
    move x0,a               ; saw: v = u
    move a,x:(r3+$15)
    mpy x0,x0,b             ; p = u^2
    bra dpw0
sq0:
    move x0,a               ; square: v = sign(u)
    tst a
    move x:(r3+$20),a
    move x:(r3+$21),x1
    tmi x1,a
    move a,x:(r3+$15)
    move x0,a
    add x1,a                ; u + 1 (mod 2)
    move a1,y0
    mpy x0,x0,b
    mac -y0,y0,b            ; p = u^2 - (u + 1)^2
dpw0:
    move x:(r3+$6),a
    tst a
    beq done0
    move x:(r3+$a),a        ; the previous p, sign-extended (a square's is negative half the time)
    move x:(r3+$b),a0
    move b1,x:(r3+$a)
    move b0,x:(r3+$b)       ; this one
    sub a,b                 ; D = p - p', |D| <= 2 inc + inc^2
    move x:(r3+$11),a
    asl a
    asl a
    move a,x0               ; 4 inc: the quotient must stay below 1 (a saw's D reaches 2 inc + inc^2, a square's is exactly 2 inc)
    tfr b,a
    abs a
    andi #$fe,ccr
    rep #<$10               ; rep #16 (not in the assembler's table)
    div x0,a                ; |D| / (4 inc), 16 bits in a0
    move a0,a               ; a0 = 8 bits left of the dividend, 16 of the quotient
    lsl #$8,a               ; a1 = q (the leftover bits fall off)
    move a1,x1
    move x1,a               ; a = q alone
    neg a
    tst b
    tpl x1,a                ; the sign of D
    asl a                   ; x2 for the 4 inc
    move a,x:(r3+$15)       ; v = the band-limited saw / square
    bra done0
sm0:
    move x:(r3+$22),x1
    sub x1,a                ; shape - 2
    bne sine0
    move x0,a               ; triangle: 2|u| - 1
    abs a
    asl a
    move x:(r3+$20),x1
    sub x1,a
    move a,x:(r3+$15)
    bra done0
sine0:
    move x0,a               ; sine: s = 4 u (1 - |u|), s' = s + K225 (s|s| - s)  (as TZFM)
    abs a
    move x:(r3+$20),b
    sub a,b
    move b,y0
    mpy y0,x0,a
    asl #$2,a,a
    move a,x0               ; s
    abs a
    move a,y0
    mpy y0,x0,a
    move x0,b
    sub b,a
    move a,x1
    move x:(r3+$23),y1
    mpy y1,x1,a
    add x0,a
    move a,x:(r3+$15)
done0:
    move x:(r3+$12),x1
    move x:(r3+$8),a
    add x1,a                ; phase += inc (wraps in a1)
    move a1,x:(r3+$8)
    move a1,x0              ; u, the signed phase
    move x:(r3+$2),a
    move x:(r3+$22),b
    cmp b,a
    bge sm1                 ; triangle / sine
    tst a
    bne sq1
    move x0,a               ; saw: v = u
    move a,x:(r3+$16)
    mpy x0,x0,b             ; p = u^2
    bra dpw1
sq1:
    move x0,a               ; square: v = sign(u)
    tst a
    move x:(r3+$20),a
    move x:(r3+$21),x1
    tmi x1,a
    move a,x:(r3+$16)
    move x0,a
    add x1,a                ; u + 1 (mod 2)
    move a1,y0
    mpy x0,x0,b
    mac -y0,y0,b            ; p = u^2 - (u + 1)^2
dpw1:
    move x:(r3+$6),a
    tst a
    beq done1
    move x:(r3+$c),a        ; the previous p, sign-extended (a square's is negative half the time)
    move x:(r3+$d),a0
    move b1,x:(r3+$c)
    move b0,x:(r3+$d)       ; this one
    sub a,b                 ; D = p - p', |D| <= 2 inc + inc^2
    move x:(r3+$12),a
    asl a
    asl a
    move a,x0               ; 4 inc: the quotient must stay below 1 (a saw's D reaches 2 inc + inc^2, a square's is exactly 2 inc)
    tfr b,a
    abs a
    andi #$fe,ccr
    rep #<$10               ; rep #16 (not in the assembler's table)
    div x0,a                ; |D| / (4 inc), 16 bits in a0
    move a0,a               ; a0 = 8 bits left of the dividend, 16 of the quotient
    lsl #$8,a               ; a1 = q (the leftover bits fall off)
    move a1,x1
    move x1,a               ; a = q alone
    neg a
    tst b
    tpl x1,a                ; the sign of D
    asl a                   ; x2 for the 4 inc
    move a,x:(r3+$16)       ; v = the band-limited saw / square
    bra done1
sm1:
    move x:(r3+$22),x1
    sub x1,a                ; shape - 2
    bne sine1
    move x0,a               ; triangle: 2|u| - 1
    abs a
    asl a
    move x:(r3+$20),x1
    sub x1,a
    move a,x:(r3+$16)
    bra done1
sine1:
    move x0,a               ; sine: s = 4 u (1 - |u|), s' = s + K225 (s|s| - s)  (as TZFM)
    abs a
    move x:(r3+$20),b
    sub a,b
    move b,y0
    mpy y0,x0,a
    asl #$2,a,a
    move a,x0               ; s
    abs a
    move a,y0
    mpy y0,x0,a
    move x0,b
    sub b,a
    move a,x1
    move x:(r3+$23),y1
    mpy y1,x1,a
    add x0,a
    move a,x:(r3+$16)
done1:
    move x:(r3+$13),x1
    move x:(r3+$9),a
    add x1,a                ; phase += inc (wraps in a1)
    move a1,x:(r3+$9)
    move a1,x0              ; u, the signed phase
    move x:(r3+$2),a
    move x:(r3+$22),b
    cmp b,a
    bge sm2                 ; triangle / sine
    tst a
    bne sq2
    move x0,a               ; saw: v = u
    move a,x:(r3+$17)
    mpy x0,x0,b             ; p = u^2
    bra dpw2
sq2:
    move x0,a               ; square: v = sign(u)
    tst a
    move x:(r3+$20),a
    move x:(r3+$21),x1
    tmi x1,a
    move a,x:(r3+$17)
    move x0,a
    add x1,a                ; u + 1 (mod 2)
    move a1,y0
    mpy x0,x0,b
    mac -y0,y0,b            ; p = u^2 - (u + 1)^2
dpw2:
    move x:(r3+$6),a
    tst a
    beq done2
    move x:(r3+$e),a        ; the previous p, sign-extended (a square's is negative half the time)
    move x:(r3+$f),a0
    move b1,x:(r3+$e)
    move b0,x:(r3+$f)       ; this one
    sub a,b                 ; D = p - p', |D| <= 2 inc + inc^2
    move x:(r3+$13),a
    asl a
    asl a
    move a,x0               ; 4 inc: the quotient must stay below 1 (a saw's D reaches 2 inc + inc^2, a square's is exactly 2 inc)
    tfr b,a
    abs a
    andi #$fe,ccr
    rep #<$10               ; rep #16 (not in the assembler's table)
    div x0,a                ; |D| / (4 inc), 16 bits in a0
    move a0,a               ; a0 = 8 bits left of the dividend, 16 of the quotient
    lsl #$8,a               ; a1 = q (the leftover bits fall off)
    move a1,x1
    move x1,a               ; a = q alone
    neg a
    tst b
    tpl x1,a                ; the sign of D
    asl a                   ; x2 for the 4 inc
    move a,x:(r3+$17)       ; v = the band-limited saw / square
    bra done2
sm2:
    move x:(r3+$22),x1
    sub x1,a                ; shape - 2
    bne sine2
    move x0,a               ; triangle: 2|u| - 1
    abs a
    asl a
    move x:(r3+$20),x1
    sub x1,a
    move a,x:(r3+$17)
    bra done2
sine2:
    move x0,a               ; sine: s = 4 u (1 - |u|), s' = s + K225 (s|s| - s)  (as TZFM)
    abs a
    move x:(r3+$20),b
    sub a,b
    move b,y0
    mpy y0,x0,a
    asl #$2,a,a
    move a,x0               ; s
    abs a
    move a,y0
    mpy y0,x0,a
    move x0,b
    sub b,a
    move a,x1
    move x:(r3+$23),y1
    mpy y1,x1,a
    add x0,a
    move a,x:(r3+$17)
done2:
; --- mix: w0 v0 + w1 (v1 + v2), weights per shape from the table, clipped (Braids' CLIP)
    move x:(r3+$2),a
    lsl #$1,a               ; 2 Shape
    move r3,b
    add a,b
    add #<$28,b
    move b1,r2
    nop
    move x:(r2)+,x1         ; w0
    move x:(r2),y1          ; w1
    move x:(r3+$15),x0
    mpy x1,x0,b
    move x:(r3+$16),x0
    mac x0,y1,b
    move x:(r3+$17),x0
    mac x0,y1,b             ; up to +-1.75 in the 56-bit b
    move b,x0               ; clipped to +-1
    move x:(r3+$5),y1
    mpy x0,y1,a
    asr #$2,a,a             ; an oscillator's level: a quarter of the word
    tfr a,b
    move r3,a
    move x:(r3+$27),x0
    add x0,a
    move a1,r3              ; r3 -> past the data
    nop                     ; the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
