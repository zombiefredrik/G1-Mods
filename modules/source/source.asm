; Source (G1-Mods, frame8's variant 34): a looping shift register that chance rewrites (a Turing Machine)
; with the Source of Uncertainty's way of shaping where the values fall, and a data input that makes it
; a Rungler. From NM 3.03 Dirty (its type 101), written again for this dialect.
;   inputs 0 Clk, 1 Rst, 2 Data, 3 Prob CV, 4 Bias CV      outputs 0 X1, 1 X2, 2 Smooth, 3 Gate
;   parameters 0 Prob, 1 Length (1-16), 2 Spread, 3 Bias, 4 Slew, 5 Mode, 6 Bits (3-8)
; Control rate. On a rising edge of Clk the 16-bit register moves one bit down and a new bit comes in at
; the top: by Mode the bit leaving the loop (bit 16 - Length), the Data input, or the two XORed; then a
; coin may flip it. Prob 0 never flips (a loop of Length steps), 64 flips half the time, 127 always (the
; loop comes back inverted, 2 x Length steps); Prob CV adds two knob steps a unit. Rst loads 16 fresh
; random bits. The coin is a 24-bit xorshift stepped every tick, mixed once with the instance's address
; so two Sources differ.
; X1 is the newest 8 bits as a level, X2 the 8 older ones (the same tune 8 clocks later); Bits keeps
; only the top 3 to 8 of each. Both are shaped: u' = u + k u (1 - u), k = Bias (-1 .. 1, with its CV),
; then around the centre, d = u' - 1/2: Spread under 64 squeezes toward it, x = 1/2 + d + t (2c|c| - d)
; with c = 2d|d| and t = (64 - Spread) / 64 (the ends still come, rarely); 64 leaves it; over 64 it is
; 1/2 + d Spread / 64, clamped, so the values pile up at the ends. Full is the logic high. Smooth is X1
; through a one-pole slew (2^(Slew / 8) ticks). Gate is the newest bit, while Clk is high. 8 LEDs: the
; newest 8 bits.
; The work is cut in three so the dearest tick is cheaper: the tick with an edge moves the register and
; sets its bytes, the LEDs and the gate; X1 and X2 are shaped on the two ticks after it, one each (Bias,
; its CV and Spread are read then), so within 1/8000 s. An edge cannot come on two ticks in a row (it
; needs Clk low in between); when one comes every second tick, the two take turns at being shaped first,
; so each is still shaped at every second edge.
; X data (40 words): [0] KTH, [1] KHI, [2] KM16, [3] KONE, [4] KHALF, [5] KM8, [6] K7F, [7] K3F,
;   [8] KM40, [9] K1, [10] PROB, [11] LEN, [12] SPREAD, [13] BIAS, [14] SLEW, [15] MODE, [16] TMASK,
;   [17] SEED, [18] SEEDED, [19] PCLK, [20] PRST, [21] REG, [22] RAW0, [23] RAW1, [24] HX0, [25] HX1,
;   [26] SMH, [27] SML, [28] HG, [29] TK, [30] LEDW, [31] TCLK, [32] TRST, [33] TDAT, [34] TDB,
;   [35] TFB, [36] TFLIP, [37] OWE1, [38] OWE2, [39] FIRST.
; r3 stays at the data's start. Word 0 runs in the previous module's nop slot (no a or b); no branch
; lands on the nop slot or after it.

    move x:$0,x0            ; @in0  Clk
    move x:$0,x1            ; @in1  Rst
    move x:$0,y0            ; @in2  Data
    move x0,x:(r3+$1f)          ;       parked: the coin uses the registers
    move x1,x:(r3+$20)
    move y0,x:(r3+$21)
; the coin: seeded with the instance's address on the first tick, then a step every tick
    move x:(r3+$12),a
    tst a
    bne rng
    move x:(r3+$1),x0
    move x0,x:(r3+$12)
    move r3,a
    lsl #$4,a
    move x:(r3+$11),x1
    eor x1,a
    move a1,x:(r3+$11)
rng:
    move x:(r3+$11),a
    move a1,x1
    lsl #$3,a
    eor x1,a
    move a1,x1
    lsr #$7,a
    eor x1,a
    move a1,x1
    lsl #$9,a
    eor x1,a
    move a1,x:(r3+$11)
; Rst: a rising edge loads 16 random bits
    move x:(r3),y0           ;       y0 = the threshold
    move x:(r3+$1),y1           ;       y1 = high
    clr b
    move x:(r3+$20),a
    cmp y0,a
    tfr y1,b ifgt
    move x:(r3+$14),a
    move b1,x:(r3+$14)
    sub a,b
    ble clk
    move x:(r3+$11),a
    move x:(r3+$2),x1
    and x1,a
    move a1,x:(r3+$15)
    bra upd
; Clk: on a rising edge the register moves and the new bit comes in
clk:
    clr b
    move x:(r3+$1f),a
    cmp y0,a
    tfr y1,b ifgt
    move x:(r3+$13),a
    move b1,x:(r3+$13)
    sub a,b
    ble owed
    move x:(r3+$9),y1            ;       y1 = 1 from here
    clr b
    move x:(r3+$21),a
    cmp y0,a
    tfr y1,b ifgt
    move b1,x:(r3+$22)           ;       the data bit
    move x:$0,x0            ; @in3  Prob CV
    tfr x0,a
    asl #$2,a,a
    move x:(r3+$a),x1
    add x1,a                ;       Prob + 4 CV
    move x:(r3+$6),x1
    cmp x1,a
    tfr x1,a ifgt
    tst a
    clr a ifmi              ;       0 .. 127 << 16
    lsr #$10,a
    move a1,x0
    lsl #$9,a
    tfr x0,b
    lsl #$3,b
    add b,a                 ;       the threshold, 520 p: 127 is always over a 16-bit draw
    move x:(r3+$11),b
    move x:(r3+$2),x1
    and x1,b
    move b1,x1              ;       the draw, 16 bits
    clr b
    sub x1,a
    tfr y1,b ifgt           ;       b = flip
    move b1,x:(r3+$24)
    move x:(r3+$b),x0           ;       16 - Length
    move x:(r3+$15),a
    lsr x0,a
    and y1,a                ;       the bit leaving the loop
    move a1,x:(r3+$23)
    move x:(r3+$22),x1
    eor x1,a
    move a1,y0              ;       y0 = it XOR the data bit
    move x:(r3+$23),x0
    move x:(r3+$f),a
    cmp #<$1,a
    move x:(r3+$22),b            ;       Mode 1: the data bit
    tfr x0,b iflt           ;       Mode 0: the loop's
    tfr y0,b ifgt           ;       Mode 2: both
    move x:(r3+$24),x1
    tfr b,a
    eor x1,a                ;       the new bit
    lsl #$f,a
    move x:(r3+$15),b
    lsr b
    move a1,x1
    or x1,b
    move b1,x:(r3+$15)
; the register's two bytes, the LEDs, the gate
upd:
    move x:(r3+$15),a
    lsr #$8,a
    move a1,x:(r3+$1e)          ;       the newest 8 bits, all of them
    move x:(r3+$10),x1
    and x1,a
    move a1,x:(r3+$16)
    move x:(r3+$15),b
    move x:(r3+$5),x0
    and x0,b
    and x1,b
    move b1,x:(r3+$17)
    move x:(r3+$1),x0
    clr b
    move x:(r3+$1e),a
    lsr #$7,a
    tst a
    tfr x0,b ifne           ;       the newest bit as a gate
    move b1,x:(r3+$1c)
    move x:(r3+$9),x1
    move x1,x:(r3+$25)          ;       X1 and X2 are owed: the ticks after this one shape them,
    move x1,x:(r3+$26)          ;       one a tick
    bra outs
; a tick with no edge: one of the shapes, if one is owed
owed:
    move x:(r3+$25),a
    tst a
    bne some
    move x:(r3+$26),a
    tst a
    beq outs
some:
; Bias with its CV, as a fraction -1 .. 1
    move x:$0,y1            ; @in4  Bias CV
    tfr y1,a
    asl #$2,a,a
    move x:(r3+$d),x1
    add x1,a
    move x:(r3+$7),x1
    cmp x1,a
    tfr x1,a ifgt
    move x:(r3+$8),x1
    cmp x1,a
    tfr x1,a iflt
    asl a
    move a1,x:(r3+$1d)
    move x:(r3+$26),b
    tst b
    beq do1                 ;       X2 is not owed: X1 is
    move x:(r3+$25),a
    tst a
    beq do2                 ;       only X2
    move x:(r3+$27),a           ;       both: they take turns at being first, so a clock that comes
    tst a                   ;       every second tick still has each shaped at every second edge
    bne second
    move x:(r3+$9),x1
    move x1,x:(r3+$27)
    bra do1
second:
    clr a
    move a,x:(r3+$27)
do2:
    clr a
    move a,x:(r3+$26)
    bra x2
do1:
    clr a
    move a,x:(r3+$25)
; X1: u' = u + k u (1 - u), then around the centre by Spread, clamped, full = high
    move x:(r3+$16),a
    lsl #$f,a               ;       u, the byte as a fraction
    move a1,x0
    move x:(r3+$3),b
    sub a,b                 ;       1 - u
    move b,y0
    mpy y0,x0,b             ;       u (1 - u)
    move b,y0
    move x:(r3+$1d),y1
    mpy y1,y0,b             ;       k u (1 - u)
    add x0,b                ;       u'
    move x:(r3+$4),x1
    sub x1,b                ;       d = u' - 1/2
    move b,x0
    move x:(r3+$c),a
    sub x1,a                ;       Spread - 64
    bgt wide1
    neg a                   ;       narrow: t = (64 - Spread) / 64
    move x:(r3+$7),x1
    cmp x1,a
    tfr x1,a ifgt
    asl a
    move a,y1               ;       t
    tfr b,a
    abs a
    move a,y0
    mpy y0,x0,a
    asl a                   ;       c = 2 d |d|
    move a,x1
    abs a
    move a,y0
    mpy x1,y0,a
    asl a                   ;       2 c |c|
    sub x0,a
    move a,x1
    mpy y1,x1,a             ;       t (2 c |c| - d)
    add x0,a
    tfr a,b
    bra join1
wide1:
    move x:(r3+$c),y0        ;       wide: d Spread / 64
    mpy y0,x0,b
    asl b
join1:
    move x:(r3+$4),x1
    add x1,b
    tst b
    clr b ifmi
    move x:(r3+$3),x1
    cmp x1,b
    tfr x1,b ifgt
    asr #$2,b,b             ;       1 is the logic high
    move b,x:(r3+$18)
    bra outs
x2:
; X2: u' = u + k u (1 - u), then around the centre by Spread, clamped, full = high
    move x:(r3+$17),a
    lsl #$f,a               ;       u, the byte as a fraction
    move a1,x0
    move x:(r3+$3),b
    sub a,b                 ;       1 - u
    move b,y0
    mpy y0,x0,b             ;       u (1 - u)
    move b,y0
    move x:(r3+$1d),y1
    mpy y1,y0,b             ;       k u (1 - u)
    add x0,b                ;       u'
    move x:(r3+$4),x1
    sub x1,b                ;       d = u' - 1/2
    move b,x0
    move x:(r3+$c),a
    sub x1,a                ;       Spread - 64
    bgt wide2
    neg a                   ;       narrow: t = (64 - Spread) / 64
    move x:(r3+$7),x1
    cmp x1,a
    tfr x1,a ifgt
    asl a
    move a,y1               ;       t
    tfr b,a
    abs a
    move a,y0
    mpy y0,x0,a
    asl a                   ;       c = 2 d |d|
    move a,x1
    abs a
    move a,y0
    mpy x1,y0,a
    asl a                   ;       2 c |c|
    sub x0,a
    move a,x1
    mpy y1,x1,a             ;       t (2 c |c| - d)
    add x0,a
    tfr a,b
    bra join2
wide2:
    move x:(r3+$c),y0        ;       wide: d Spread / 64
    mpy y0,x0,b
    asl b
join2:
    move x:(r3+$4),x1
    add x1,b
    tst b
    clr b ifmi
    move x:(r3+$3),x1
    cmp x1,b
    tfr x1,b ifgt
    asr #$2,b,b             ;       1 is the logic high
    move b,x:(r3+$19)
; every tick: the slew, and the outputs
outs:
    move x:(r3+$e),x0          ;       the slew's shift
    move x:(r3+$1a),a
    move x:(r3+$1b),a0
    move x:(r3+$18),b
    sub a,b                 ;       X1 - Smooth, 48 bits
    asr x0,b,b
    add b,a
    move a1,x:(r3+$1a)
    move a0,x:(r3+$1b)
    move x:(r3+$18),a
    move a,x:$0             ; @out0 X1
    move x:(r3+$19),a
    move a,x:$0             ; @out1 X2
    move x:(r3+$1a),a
    move a,x:$0             ; @out2 Smooth
    move x:(r3+$13),b
    move x:(r3+$1c),x0
    clr a
    tst b
    tfr x0,a ifne           ;       the gate, while Clk is high
    lua (r3+$28),r3      ;       r3 -> past the data
    nop                     ;       the next module's word 0 goes here
    move a,x:$0             ; @out3 Gate
