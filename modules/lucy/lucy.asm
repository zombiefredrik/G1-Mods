; Lucy (G1-Mods, frame40's variant 3): Lucy's Gym, a clock that works out: four channels off one
; tempo, each a rate of its own, a shape, swing, a Euclidean pattern and dice. After what the
; clock and modulation modules of the racks do (a tempo, and outputs that divide and multiply
; it, each with a shape of its own); written new for this DSP, no code of anybody's.
;   input 0 Rst (a rising edge starts every channel again)     outputs 0..3 Out 1..4
;   parameters, nine a channel (1, 2, 3, 4): Rate, Wave, Width, Phase, Swing, Steps, Fill, Rot,
;              Prob; then Tempo, Run, Loop
; Control rate: a tick is 1/24000 s; one channel a tick, so a channel moves 6,000 times a
; second. A channel keeps its place in a pair of steps as 48 bits, and its step a tick is Tempo's
; word by Rate's, whole numbers both, so the four stay where they started against each other for
; ever. Swing makes the pair's second step start later (and shorter). At each new step the
; pattern goes one place on: Fill of its Steps sound, spread evenly (the count goes Fill up and
; Steps down, a step sounds when the count is under Fill), starting from Rot's place, which the
; knobs' routines work out; then Prob's dice may silence it. Wave is the shape a sounding step
; has: Gate (high for Width of it), Down, Up, Tri, Sine, Rnd (a random value held), Chaos (the
; logistic map, z = r z (1 - z), a step on at every step that sounds, held) or Glide (the same,
; going from the last value to this step's). A step that does not sound leaves the chaos where
; it is, and Rnd, Chaos and Glide keep their value through it (the other shapes are 0 there).
; A step has two throws of the dice, one for Prob and one for Rnd's value. Width is how wild the chaos is: r from 3.25, two
; values in turn, by four and eight to chaos from about 3.57, to 3.99. With Loop on, a pattern's
; first step starts the channel's dice and its chaos from Loop's number: every round of the
; pattern is the same, for Prob, Rnd, Chaos and Glide.
; X data (118 words):
; [0] Rst as it was, [1] this tick's channel, as its words' number, [2] Tempo's word,
; [3] and 0 while it is stopped, [4] Run, [5] as it was, [6] the starts so far, [7] Loop,
; [8] $0343fd: the dice's multiplier, [9] channel 1's output,, [10] 2's,, [11] 3's,, [12] 4's,
; [13] the words of all this data, [14] channel 1: Rate, as 48 times its steps a beat,,
; [15] Phase,, [16] its place in a pair of steps, -1..1,, [17] and that place's low word,,
; [18] the start it has seen,, [19] Swing: where the second step starts,,
; [20] 1 / the first step's length,, [21] a quarter of 1 / the second's,,
; [22] which step of the pair it was in,, [23] Steps,, [24] Fill,, [25] the step of the pattern,,
; [26] the pattern's count at Rot's place,, [27] the pattern's count,,
; [28] the channel's own part of a round's first dice,, [29] its dice,, [30] Prob,,
; [31] Width as the chaos's r, a quarter of it,, [32] the chaos's value this step,,
; [33] and the step before,, [34] Rnd's value,, [35] whether the step sounds,, [36] Wave,,
; [37] Width,, [38] where its output's word is,, [39] where the next channel's words are,
; [40] channel 2: Rate, as 48 times its steps a beat,, [41] Phase,,
; [42] its place in a pair of steps, -1..1,, [43] and that place's low word,,
; [44] the start it has seen,, [45] Swing: where the second step starts,,
; [46] 1 / the first step's length,, [47] a quarter of 1 / the second's,,
; [48] which step of the pair it was in,, [49] Steps,, [50] Fill,, [51] the step of the pattern,,
; [52] the pattern's count at Rot's place,, [53] the pattern's count,,
; [54] the channel's own part of a round's first dice,, [55] its dice,, [56] Prob,,
; [57] Width as the chaos's r, a quarter of it,, [58] the chaos's value this step,,
; [59] and the step before,, [60] Rnd's value,, [61] whether the step sounds,, [62] Wave,,
; [63] Width,, [64] where its output's word is,, [65] where the next channel's words are,
; [66] channel 3: Rate, as 48 times its steps a beat,, [67] Phase,,
; [68] its place in a pair of steps, -1..1,, [69] and that place's low word,,
; [70] the start it has seen,, [71] Swing: where the second step starts,,
; [72] 1 / the first step's length,, [73] a quarter of 1 / the second's,,
; [74] which step of the pair it was in,, [75] Steps,, [76] Fill,, [77] the step of the pattern,,
; [78] the pattern's count at Rot's place,, [79] the pattern's count,,
; [80] the channel's own part of a round's first dice,, [81] its dice,, [82] Prob,,
; [83] Width as the chaos's r, a quarter of it,, [84] the chaos's value this step,,
; [85] and the step before,, [86] Rnd's value,, [87] whether the step sounds,, [88] Wave,,
; [89] Width,, [90] where its output's word is,, [91] where the next channel's words are,
; [92] channel 4: Rate, as 48 times its steps a beat,, [93] Phase,,
; [94] its place in a pair of steps, -1..1,, [95] and that place's low word,,
; [96] the start it has seen,, [97] Swing: where the second step starts,,
; [98] 1 / the first step's length,, [99] a quarter of 1 / the second's,,
; [100] which step of the pair it was in,, [101] Steps,, [102] Fill,,
; [103] the step of the pattern,, [104] the pattern's count at Rot's place,,
; [105] the pattern's count,, [106] the channel's own part of a round's first dice,,
; [107] its dice,, [108] Prob,, [109] Width as the chaos's r, a quarter of it,,
; [110] the chaos's value this step,, [111] and the step before,, [112] Rnd's value,,
; [113] whether the step sounds,, [114] Wave,, [115] Width,, [116] where its output's word is,,
; [117] where the next channel's words are.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it.

    move x:(r3),x1          ;       Rst as it was
    move x:$0,a             ; @in0  Rst
    move #$7f,x0
    clr b
    tst a
    tgt x0,b
    move b1,x:(r3)
    sub x1,b                ;       above 0: Rst's rising edge
    move x:(r3+$4),a
    move x:(r3+$5),x1
    move a1,x:(r3+$5)
    ble nors
    bra start
nors:
    cmp x1,a
    ble norun
start:
    move x:(r3+$6),b            ;       Rst, or Run turned on: a new start
    add #<$1,b
    move b1,x:(r3+$6)
norun:
    move x:(r3+$2),b
    tst a
    clr b ifeq              ;       stopped: nothing moves
    move b1,x:(r3+$3)
    move r3,a
    move x:(r3+$1),x0
    add x0,a
    move a1,r2
; --- a channel (r2 at its words): its place in a pair of steps, four ticks on
    move x:(r3+$3),x0
    move x:(r2)+,y0
    mpy y0,x0,b             ;       Tempo by Rate: 48 bits, so the four never part
    asl #$8,b,b
    move x:(r2)+,x1
    move r2,r1
    move x:(r2)+,a
    move x:(r2)+,a0
    add b,a
    move x:(r2)+,b
    move x:(r3+$6),x0
    cmp x0,b
    beq goinga
    move #$80,a             ;       a new start: the pair's beginning,
    move a1,x:(r1)+
    move a0,x:(r1)+
    move x0,x:(r1)+
    lua (r2+$3),r1
    move #$40,y1
    move y1,x:(r1)          ;       neither step yet,
    lua (r2+$6),r1
    move #$7e,y1
    move y1,x:(r1)          ;       and the pattern's last step, so the next is its first
    bra placeda
goinga:
    move a1,x:(r1)+         ;       wrapped: a pair is -1..1
    move a0,x:(r1)+
placeda:
    tfr x1,b
    move a1,y1
    add y1,b
    move b1,x0              ;       p: the place with Phase, wrapped
; --- which step of the pair, and how far into it (y0): Swing puts the second step's start at SP
    move x:(r2)+,y1
    tfr x0,a
    sub y1,a                ;       p - SP: below 0 in the first step
    move x:(r2)+,y0
    move x:(r2)+,y1
    blt firsta
    move a,x0
    mpy x0,y1,a             ;       the second step: (p - SP) / (1 - SP)
    move #$7f,b
    bra whicha
firsta:
    tfr x0,b
    move #$80,x0
    sub x0,b                ;       the first: (p + 1) / (1 + SP)
    asr b
    asr b
    move b,x0
    mpy y0,x0,a
    clr b
whicha:
    asl #$2,a,a
    move a,y0               ;       y0: how far into the step, 0..1
    move x:(r2),x1         ;       the step it was in,
    cmp x1,b
    move b1,x:(r2)+         ;       and is in now
    beq samea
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
    bne dicea
    move x:(r3+$7),a           ;       the pattern's first step, and Loop on: the round's dice start from Loop's
    tst a
    beq dicea
    add y1,a                ;       number and the channel's own, so every round throws the same
    move a1,x0
    asr a
    asr a
    move #$20,x1
    add x1,a
    move a1,x:(r2+$3)       ;       and its chaos from a quarter of that number and a quarter (CZ)
dicea:
    move x:(r3+$8),x1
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
    bra shapea
samea:
    lua (r2+$b),r2          ;       past the pattern's words and the chaos's
    move x:(r2)+,x1
    move x:(r2)+,b
; --- the step's shape by Wave (y0 how far into the step, x1 its random value, b whether it sounds)
shapea:
    move x:(r2)+,a         ;       Wave, as its shape's distance from the branch (the knob's routine)
    move x:(r2)+,x0
    move a1,r1
jumpwa:
    bra r1                  ;       @to gatea downa upa tria sinea rnda chaosa glidea
rnda:
    move x:(r2-$4),a        ;       5 Rnd: the random value of the last step that sounded, held
    move #$7f,b
    bra levela
chaosa:
    move x:(r2-$6),a        ;       6 Chaos: the chaos's value, held, through the steps that do not sound too
    move #$7f,b
    bra levela
glidea:
    move x:(r2-$5),x0       ;       7 Glide: from the last value to this step's (the same two when it does not sound)
    move #$7f,b
    move x:(r2-$6),a
    sub x0,a
    move a,y1
    tfr x0,a
    mac y1,y0,a
    bra levela
gatea:
    tfr y0,a                ;       0 Gate: high for Width of the step
    cmp x0,a
    move #$0,a
    move #$7f,x0
    tlt x0,a
    bra levela
downa:
    move #$7f,a             ;       1 Down: from the top to 0
    sub y0,a
    bra levela
upa:
    tfr y0,a                ;       2 Up
    bra levela
tria:
    tfr y0,a                ;       3 Tri: 1 - |2 y - 1|
    asl a
    move #$80,x0
    add x0,a
    abs a
    neg a
    move #$7f,x0
    add x0,a
    bra levela
sinea:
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
levela:
    move a,x0
    move b,y1
    mpy x0,y1,a             ;       nothing when the step does not sound
    asr a
    asr a                   ;       a quarter of the word: a logic high, a control signal's top
    move x:(r2)+,x0
    move r3,b
    add x0,b
    move b1,r1
    move a,x:(r1)

    move x:(r2)+,x0
    move x0,x:(r3+$1)
; --- every tick: the four outputs, low while it is stopped
    move x:(r3+$3),b
    tst b
    move x:(r3+$9),a
    clr a ifeq
    move a,x:$0             ; @out0 Out 1
    move x:(r3+$a),a
    clr a ifeq
    move a,x:$0             ; @out1 Out 2
    move x:(r3+$b),a
    clr a ifeq
    move a,x:$0             ; @out2 Out 3
    move x:(r3+$c),b
    clr b ifeq
    move r3,a
    move x:(r3+$d),x0
    add x0,a
    move a1,r3
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out3 Out 4
