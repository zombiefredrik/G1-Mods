; Lucy (G1-Mods, frame16's variant 3): Lucy's Gym, a lane of a clock that works out: a rate of its
; own against the clock, a shape, swing, a Euclidean pattern and dice. One module is one lane; as
; many as are wanted go on one clock. After what the clock and modulation modules of the racks do
; (outputs that divide and multiply a tempo, each with a shape of its own); written new for this
; DSP, no code of anybody's.
;   inputs 0 Clk (the clock, 24 pulses a beat: a rising edge is a pulse), 1 Rst (a rising edge
;   starts the lane again)     output 0 Out
;   parameters Rate, Wave, Width, Phase, Swing, Steps, Fill, Rot, Prob, Loop
; Control rate: a tick is 1/24000 s. It has no tempo of its own and no switch: it follows Clk, as
; the synth's own sequencers do, and stands still when the clock does. The lane keeps its place
; in a pair of steps as 48 bits, as it was at the last pulse: every pulse takes it the same way
; on (Rate's steps a beat over 24, worked out by the knob's routine), so the steps that fall on a
; pulse are on it, and lanes on one clock stay where they started against each other. Between
; two pulses the place goes on by how far into the pulse it is, which is a guess: the ticks the
; last pulse took, kept as their inverse and trimmed at every pulse by where the guess had come
; (twice as far or half as far at most at a time: a new tempo is found in a few pulses). The
; guess never takes the place past the next pulse's: a late pulse is waited for.
; Swing makes the pair's second step start later (and shorter). At each new step the pattern goes
; one place on: Fill of its Steps sound, spread evenly (the count goes Fill up and Steps down, a
; step sounds when the count is under Fill), starting from Rot's place, which the knobs' routines
; work out; then Prob's dice may silence it. Wave is the shape a sounding step has: Gate (high
; for Width of it), Down, Up, Tri, Sine, Rnd (a random value held), Chaos (the logistic map,
; z = r z (1 - z), a step on at every step that sounds, held) or Glide (the same, going from the
; last value to this step's). A step that does not sound leaves the chaos where it is, and Rnd,
; Chaos and Glide keep their value through it (the other shapes are 0 there). A step has two
; throws of the dice, one for Prob and one for Rnd's value. Width is how wild the chaos is: r
; from 3.25, two values in turn, by four and eight to chaos from about 3.57, to 3.99. With Loop
; on, a pattern's first step starts the lane's dice and its chaos from Loop's number: every
; round of the pattern is the same, for Prob, Rnd, Chaos and Glide.
; A module costs what its dearest tick costs. Every tick has the two edges and the pulse's
; guess; the lane's own work is three turns, one a tick: 0 its place and which step of the pair
; it is in, and how far; 1 a new step's place in the pattern and its dice; 2 the chaos a step on,
; the shape and the level. So the lane moves 8,000 times a second: an edge is within 125
; microseconds of where it should be.
; X data (47 words):
; [0] Clk as it was, [1] Rst as it was, [2] this tick's turn, as its distance from the jump,
; [3] the starts so far, [4] the pulses so far, [5] 64 / the ticks a pulse, as it is guessed,
; [6] the least that guess may be, [7] half of how far into the pulse it is, by that guess,,
; [8] and its low word, [9] how far into the pulse, 1 at most: what the lane goes by, [10] Loop,
; [11] $0343fd: the dice's multiplier, [12] the turn after the first,, [13] after the second,,
; [14] and after the third: the first, [15] how far into its step the lane is,
; [16] not 0: the step is a new one,
; [17] a new step: whether it sounds, by the pattern and Prob,, [18] and its throw for Rnd,
; [19] the output, [20] the words of all this data,
; [21] the lane: how far a pulse takes it, a 64th of that, a pair of steps 2,,
; [22] and that's low word,, [23] Phase,,
; [24] its place in a pair of steps at the last pulse, -1..1,, [25] and that place's low word,,
; [26] the start it has seen,, [27] the pulses it has seen,,
; [28] Swing: where the second step starts,, [29] 1 / the first step's length,,
; [30] a quarter of 1 / the second's,, [31] which step of the pair it was in,, [32] Steps,,
; [33] Fill,, [34] the step of the pattern,, [35] the pattern's count at Rot's place,,
; [36] the pattern's count,, [37] the lane's own part of a round's first dice,, [38] its dice,,
; [39] Prob,, [40] Width as the chaos's r, a quarter of it,, [41] the chaos's value this step,,
; [42] and the step before,, [43] Rnd's value,, [44] whether the step sounds,, [45] Wave,,
; [46] Width.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it.

    move x:(r3),x1          ;       Clk as it was
    move x:$0,a             ; @in0  Clk
    move #$7f,x0
    clr b
    tst a
    tgt x0,b
    move b1,x:(r3)
    sub x1,b
    move b1,y1              ;       y1 above 0: Clk's rising edge, a pulse
    move x:(r3+$1),x1          ;       Rst as it was
    move x:$0,a             ; @in1  Rst
    clr b
    tst a
    tgt x0,b
    move b1,x:(r3+$1)
    sub x1,b                ;       above 0: Rst's rising edge
    ble nors
    move x:(r3+$3),b            ;       a new start (the pulse it is in goes on: the steps stay on the pulses)
    add #<$1,b
    move b1,x:(r3+$3)
nors:
; --- how far into the pulse: a pulse puts it at 0 and trims the guess of a pulse's length by where it had come
    move x:(r3+$5),y0
    move x:(r3+$7),b
    move y1,a
    tst a
    ble nopulse
    move x:(r3+$4),a
    add #<$1,a
    move a1,x:(r3+$4)
    move b1,x0              ;       h, half of how far it had come by the guess (1 is on time)
    mpy -y0,x0,b
    add y0,b
    asl b                   ;       the guess times 2 (1 - h): right at once when it was right, by halves or doubles else
    move x:(r3+$6),x0
    cmp x0,b
    tlt x0,b                ;       never 0: it would stay there
    move b,x0
    move x0,x:(r3+$5)
    clr b
    bra kept
nopulse:
    move x:(r3+$8),b0
    move y0,a
    asr #$7,a,a
    add a,b                 ;       a tick on by the guess,
    move #$60,x0
    cmp x0,b
    tgt x0,b                ;       held at 1 1/2: a pulse that late says the guess is twice too fast
kept:
    move b1,x:(r3+$7)
    move b0,x:(r3+$8)
    asl b
    move b,x0               ;       how far into the pulse, held at 1: a late pulse is waited for
    move x0,x:(r3+$9)
    move x:(r3+$2),a
    move a1,r1
jumpt:
    bra r1                  ;       @to ta tb tc
; === turn 0: the lane's place in a pair of steps, from the pulses and how far into this one; which step, how far
ta:
    move x:(r3+$c),x1
    move x1,x:(r3+$2)
    lua (r3+$15),r2
; --- the place in a pair of steps, from the pulses and how far into this one
    move x:(r2)+,y0
    move x:(r2)+,y1
    move x:(r2)+,x1
    move r2,r1
    move x:(r2)+,a
    move x:(r2)+,a0
    move x:(r2)+,b
    move x:(r3+$3),x0
    cmp x0,b
    beq going
    move x:(r3+$9),y1            ;       (y1: DL is not wanted here; x0 is the starts, kept below)
    mpy y1,y0,b             ;       a new start: the pair's beginning, less how far into the pulse it is (so
    asl #$6,b,b             ;       the lane is at the beginning now, and the next pulse takes it on from there:
    move #$80,a             ;       after a stopped clock, the beginning is at the clock's first pulse),
    sub b,a
    move a1,x:(r1)+
    move a0,x:(r1)+
    move x0,x:(r1)+
    move x:(r3+$4),x0
    move x0,x:(r1)          ;       the pulses so far seen,
    lua (r2+$4),r1
    move #$40,x0
    move x0,x:(r1)          ;       neither step yet,
    lua (r2+$7),r1
    move #$7e,x0
    move x0,x:(r1)          ;       and the pattern's last step, so the next is its first
    bra placed
going:
    move x:(r3+$4),x0
    move x:(r2),b
    cmp x0,b
    beq placed
    move x0,x:(r2)        ;       a pulse since its last turn: the place goes what a pulse takes it on,
    move y0,b
    move y1,b0
    asl #$6,b,b
    add b,a
    move a1,x:(r1)+         ;       wrapped: a pair is -1..1
    move a0,x:(r1)+
placed:
    move (r2)+
    move x:(r3+$9),x0
    mpy y0,x0,b             ;       and from there by how far into this pulse it is
    asl #$6,b,b
    add b,a
    move a1,y1
    tfr y1,b
    sub x1,b
    move b1,x0              ;       p: the place less Phase (Phase makes it later), wrapped
; --- which step of the pair, and how far into it (y0): Swing puts the second step's start at SP
    move x:(r2)+,y1
    tfr x0,a
    sub y1,a                ;       p - SP: below 0 in the first step
    move x:(r2)+,y0
    move x:(r2)+,y1
    blt first
    move a,x0
    mpy x0,y1,a             ;       the second step: (p - SP) / (1 - SP)
    move #$7f,b
    bra which
first:
    tfr x0,b
    move #$80,x0
    sub x0,b                ;       the first: (p + 1) / (1 + SP)
    asr b
    asr b
    move b,x0
    mpy y0,x0,a
    clr b
which:
    asl #$2,a,a
    move a,y0               ;       y0: how far into the step, 0..1
    move x:(r2),x1         ;       the step it was in,
    cmp x1,b
    move b1,x:(r2)+         ;       and is in now
    move y0,x:(r3+$f)
    sub x1,b
    move b1,x:(r3+$10)           ;       not 0: a new step
    bra tail
; === turn 1: a new step's place in the pattern, and its dice
tb:
    move x:(r3+$d),x1
    move x1,x:(r3+$2)
    move x:(r3+$10),a
    tst a
    beq tail
    lua (r3+$20),r2
; --- a new step: the pattern's next place (Steps, Fill, from Rot), and Prob's dice
    move x:(r2)+,x0
    move x:(r2)+,x1
    move x:(r2),a
    move #$1,y1
    add y1,a
    cmp x0,a
    clr a ifge              ;       past the last: the first
    move a1,x:(r2)+
    move x:(r2)+,y1
    move x:(r2),b
    add x1,b
    cmp x0,b
    sub x0,b ifge           ;       the count, Fill on, less Steps when it gets there
    tst a
    tfr y1,b ifeq           ;       the pattern's first step: the count at Rot's place
    move b1,x:(r2)+
    cmp x1,b
    move #$0,b
    move #$7f,x0
    tlt x0,b                ;       b = this step is one of the pattern's
    move x:(r2)+,y1
    move x:(r2),x0         ;       the channel's dice
    tst a
    bne dice
    move x:(r3+$a),a           ;       the pattern's first step, and Loop on: the round's dice start from Loop's
    tst a
    beq dice
    add y1,a                ;       number and the channel's own, so every round throws the same
    move a1,x0
    asr a
    asr a
    move #$20,x1
    add x1,a
    move a1,x:(r2+$3)       ;       and its chaos from a quarter of that number and a quarter (CZ)
dice:
    move x:(r3+$b),x1
    mpy x1,x0,a             ;       x = x * $0343fd: Prob's throw,
    asr a
    move a0,x0
    mpy x1,x0,a             ;       and once more: Rnd's, a throw of its own
    asr a
    move a0,x:(r2)+
    move a0,x1
    tfr x1,a
    abs a
    move a,x1               ;       Rnd's, 0..1
    tfr x0,a
    abs a
    move a,x0               ;       Prob's, 0..1
    move #$7f,y1
    mpy x0,y1,a
    move x:(r2)+,y1
    cmp y1,a
    clr b ifge              ;       Prob says no
    move b1,x:(r3+$11)
    move x1,x:(r3+$12)
    bra tail
; === turn 2: the chaos a step on, the shape and the level
tc:
    move x:(r3+$e),x1
    move x1,x:(r3+$2)
    lua (r3+$28),r2
    move x:(r3+$f),y0
    move x:(r3+$10),a
    tst a
    beq same
    move x:(r3+$11),b
    move x:(r3+$12),x1
; --- and the chaos a step on, if the step sounds: z = r z (1 - z), r from Width (3.25 to 3.99)
    move x:(r2)+,y1
    move x:(r2)+,x0
    move x0,x:(r2)-         ;       the step before's (CZP): the same as this step's when it does not sound
    tfr x0,a
    mac -x0,x0,a            ;       z - z z
    move a,x0
    mpy x0,y1,a
    asl #$2,a,a
    move x:(r2),x0
    tst b
    tfr x0,a ifeq           ;       a step that does not sound: the chaos stays where it is
    move a1,x:(r2)+         ;       this step's (CZ)
    move (r2)+
    tfr x1,a                ;       Rnd's value: the new one when the step sounds, else the one it had
    move x:(r2),x0
    tfr x0,a ifeq
    move a1,x:(r2)+
    move b1,x:(r2)+
    bra shape
same:
    lua (r2+$3),r2          ;       past the chaos's words
    move x:(r2)+,x1
    move x:(r2)+,b
; --- the step's shape by Wave (y0 how far into the step, x1 its random value, b whether it sounds)
shape:
    move x:(r2)+,a         ;       Wave, as its shape's distance from the branch (the knob's routine)
    move x:(r2)+,x0
    move a1,r1
jumpw:
    bra r1                  ;       @to gate down up tri sine rnd chaos glide
rnd:
    move x:(r2-$4),a        ;       5 Rnd: the random value of the last step that sounded, held
    move #$7f,b
    bra level
chaos:
    move x:(r2-$6),a        ;       6 Chaos: the chaos's value, held, through the steps that do not sound too
    move #$7f,b
    bra level
glide:
    move x:(r2-$5),x0       ;       7 Glide: from the last value to this step's (the same two when it does not sound)
    move #$7f,b
    move x:(r2-$6),a
    sub x0,a
    move a,y1
    tfr x0,a
    mac y1,y0,a
    bra level
gate:
    tfr y0,a                ;       0 Gate: high for Width of the step
    cmp x0,a
    move #$0,a
    move #$7f,x0
    tlt x0,a
    bra level
down:
    move #$7f,a             ;       1 Down: from the top to 0
    sub y0,a
    bra level
up:
    tfr y0,a                ;       2 Up
    bra level
tri:
    tfr y0,a                ;       3 Tri: 1 - |2 y - 1|
    asl a
    move #$80,x0
    add x0,a
    abs a
    neg a
    move #$7f,x0
    add x0,a
    bra level
sine:
    tfr y0,a                ;       4 Sine: from 0 up to the top and back, a whole cycle a step
    asl a
    move #$40,x0
    sub x0,a
    move a1,x0              ;       p = 2 y - 1/2, wrapped
    tfr x0,a
    abs a
    move a,y1
    tfr x0,a
    mac -x0,y1,a            ;       p (1 - |p|): a quarter of the parabola the oscillators' sines start from
    asl a
    move #$40,x0
    add x0,a
level:
    move a,x0
    move b,y1
    mpy x0,y1,a             ;       nothing when the step does not sound
    asr a
    asr a                   ;       a quarter of the word: a logic high, a control signal's top
    move a,x:(r3+$13)
; === every tick: the output
tail:
    move x:(r3+$13),b
    move r3,a
    move x:(r3+$14),x0
    add x0,a
    move a1,r3
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
