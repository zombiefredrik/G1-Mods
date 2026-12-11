; Lucy (G1-Mods, frame40's variant 3): Lucy's Gym, a clock that works out: four channels off one
; clock, each a rate of its own, a shape, swing, a Euclidean pattern and dice. After what the
; clock and modulation modules of the racks do (a tempo, and outputs that divide and multiply
; it, each with a shape of its own); written new for this DSP, no code of anybody's.
;   inputs 0 Clk (the clock: a rising edge is a pulse), 1 Rst (a rising edge starts every
;   channel again)     outputs 0..3 Out 1..4
;   parameters, nine a channel (1, 2, 3, 4): Rate, Wave, Width, Phase, Swing, Steps, Fill, Rot,
;              Prob; then Pulses (how many pulses are a beat), Run, Loop
; Control rate: a tick is 1/24000 s; one channel a tick, so a channel moves 6,000 times a
; second. It has no tempo of its own: it follows Clk, as the synth's own sequencers do. A channel
; keeps its place in a pair of steps as 48 bits, as it was at the last pulse: every pulse takes
; it the same way on (Rate's steps a beat over Pulses, worked out by the knobs' routines), so the
; steps that fall on a pulse are on it, and the four stay where they started against each other.
; Between two pulses the place goes on by how far into the pulse it is, which is a guess: the
; ticks the last pulse took, kept as their inverse and trimmed at every pulse by where the guess
; had come (twice as far or half as far at most at a time: a new tempo is found in a few
; pulses). The guess never takes the place past the next pulse's: a late pulse is waited for,
; so with no clock everything stands still. Swing makes the pair's second step start later (and shorter). At each new step the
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
; X data (131 words):
; [0] Clk as it was, [1] Rst as it was, [2] this tick's channel, as its words' number, [3] Run,
; [4] as it was, [5] the starts so far, [6] the pulses so far,
; [7] 64 / the ticks a pulse, as it is guessed, [8] the least that guess may be,
; [9] half of how far into the pulse it is, by that guess,, [10] and its low word,
; [11] how far into the pulse, 1 at most: what the channels go by, [12] Loop,
; [13] $0343fd: the dice's multiplier, [14] channel 1's output,, [15] 2's,, [16] 3's,, [17] 4's,
; [18] the words of all this data,
; [19] channel 1: how far a pulse takes it, a 64th of that, a pair of steps 2,,
; [20] and that's low word,, [21] Phase,,
; [22] its place in a pair of steps at the last pulse, -1..1,, [23] and that place's low word,,
; [24] the start it has seen,, [25] the pulses it has seen,,
; [26] Swing: where the second step starts,, [27] 1 / the first step's length,,
; [28] a quarter of 1 / the second's,, [29] which step of the pair it was in,, [30] Steps,,
; [31] Fill,, [32] the step of the pattern,, [33] the pattern's count at Rot's place,,
; [34] the pattern's count,, [35] the channel's own part of a round's first dice,,
; [36] its dice,, [37] Prob,, [38] Width as the chaos's r, a quarter of it,,
; [39] the chaos's value this step,, [40] and the step before,, [41] Rnd's value,,
; [42] whether the step sounds,, [43] Wave,, [44] Width,, [45] where its output's word is,,
; [46] where the next channel's words are,
; [47] channel 2: how far a pulse takes it, a 64th of that, a pair of steps 2,,
; [48] and that's low word,, [49] Phase,,
; [50] its place in a pair of steps at the last pulse, -1..1,, [51] and that place's low word,,
; [52] the start it has seen,, [53] the pulses it has seen,,
; [54] Swing: where the second step starts,, [55] 1 / the first step's length,,
; [56] a quarter of 1 / the second's,, [57] which step of the pair it was in,, [58] Steps,,
; [59] Fill,, [60] the step of the pattern,, [61] the pattern's count at Rot's place,,
; [62] the pattern's count,, [63] the channel's own part of a round's first dice,,
; [64] its dice,, [65] Prob,, [66] Width as the chaos's r, a quarter of it,,
; [67] the chaos's value this step,, [68] and the step before,, [69] Rnd's value,,
; [70] whether the step sounds,, [71] Wave,, [72] Width,, [73] where its output's word is,,
; [74] where the next channel's words are,
; [75] channel 3: how far a pulse takes it, a 64th of that, a pair of steps 2,,
; [76] and that's low word,, [77] Phase,,
; [78] its place in a pair of steps at the last pulse, -1..1,, [79] and that place's low word,,
; [80] the start it has seen,, [81] the pulses it has seen,,
; [82] Swing: where the second step starts,, [83] 1 / the first step's length,,
; [84] a quarter of 1 / the second's,, [85] which step of the pair it was in,, [86] Steps,,
; [87] Fill,, [88] the step of the pattern,, [89] the pattern's count at Rot's place,,
; [90] the pattern's count,, [91] the channel's own part of a round's first dice,,
; [92] its dice,, [93] Prob,, [94] Width as the chaos's r, a quarter of it,,
; [95] the chaos's value this step,, [96] and the step before,, [97] Rnd's value,,
; [98] whether the step sounds,, [99] Wave,, [100] Width,, [101] where its output's word is,,
; [102] where the next channel's words are,
; [103] channel 4: how far a pulse takes it, a 64th of that, a pair of steps 2,,
; [104] and that's low word,, [105] Phase,,
; [106] its place in a pair of steps at the last pulse, -1..1,, [107] and that place's low word,,
; [108] the start it has seen,, [109] the pulses it has seen,,
; [110] Swing: where the second step starts,, [111] 1 / the first step's length,,
; [112] a quarter of 1 / the second's,, [113] which step of the pair it was in,, [114] Steps,,
; [115] Fill,, [116] the step of the pattern,, [117] the pattern's count at Rot's place,,
; [118] the pattern's count,, [119] the channel's own part of a round's first dice,,
; [120] its dice,, [121] Prob,, [122] Width as the chaos's r, a quarter of it,,
; [123] the chaos's value this step,, [124] and the step before,, [125] Rnd's value,,
; [126] whether the step sounds,, [127] Wave,, [128] Width,, [129] where its output's word is,,
; [130] where the next channel's words are.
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
    move x:(r3+$3),a
    move x:(r3+$4),x1
    move a1,x:(r3+$4)
    ble nors
    bra start
nors:
    cmp x1,a
    ble norun
start:
    move x:(r3+$5),b            ;       Rst, or Run turned on: a new start (the pulse it is in goes on:
    add #<$1,b              ;       the steps stay on the pulses)
    move b1,x:(r3+$5)
norun:
    tst a
    beq phased              ;       stopped: nothing moves, a pulse is not counted
; --- how far into the pulse: a pulse puts it at 0 and trims the guess of a pulse's length by where it had come
    move x:(r3+$7),y0
    move x:(r3+$9),b
    move y1,a
    tst a
    ble nopulse
    move x:(r3+$6),a
    add #<$1,a
    move a1,x:(r3+$6)
    move b1,x0              ;       h, half of how far it had come by the guess (1 is on time)
    mpy -y0,x0,b
    add y0,b
    asl b                   ;       the guess times 2 (1 - h): right at once when it was right, by halves or doubles else
    move x:(r3+$8),x0
    cmp x0,b
    tlt x0,b                ;       never 0: it would stay there
    move b,x0
    move x0,x:(r3+$7)
    clr b
    bra kept
nopulse:
    move x:(r3+$a),b0
    move y0,a
    asr #$7,a,a
    add a,b                 ;       a tick on by the guess,
    move #$60,x0
    cmp x0,b
    tgt x0,b                ;       held at 1 1/2: a pulse that late says the guess is twice too fast
kept:
    move b1,x:(r3+$9)
    move b0,x:(r3+$a)
    asl b
    move b,x0               ;       how far into the pulse, held at 1: a late pulse is waited for
    move x0,x:(r3+$b)
phased:
    move r3,a
    move x:(r3+$2),x0
    add x0,a
    move a1,r2
; --- a channel (r2 at its words): its place in a pair of steps, from the pulses and how far into this one
    move x:(r2)+,y0
    move x:(r2)+,y1
    move x:(r2)+,x1
    move r2,r1
    move x:(r2)+,a
    move x:(r2)+,a0
    move x:(r2)+,b
    move x:(r3+$5),x0
    cmp x0,b
    beq goinga
    move #$80,a             ;       a new start: the pair's beginning,
    move a1,x:(r1)+
    move a0,x:(r1)+
    move x0,x:(r1)+
    move x:(r3+$6),x0
    move x0,x:(r1)          ;       the pulses so far seen,
    lua (r2+$4),r1
    move #$40,x0
    move x0,x:(r1)          ;       neither step yet,
    lua (r2+$7),r1
    move #$7e,x0
    move x0,x:(r1)          ;       and the pattern's last step, so the next is its first
    bra placeda
goinga:
    move x:(r3+$6),x0
    move x:(r2),b
    cmp x0,b
    beq placeda
    move x0,x:(r2)        ;       a pulse since its last turn: the place goes what a pulse takes it on,
    move y0,b
    move y1,b0
    asl #$6,b,b
    add b,a
    move a1,x:(r1)+         ;       wrapped: a pair is -1..1
    move a0,x:(r1)+
placeda:
    move (r2)+
    move x:(r3+$b),x0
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
    move x:(r3+$c),a           ;       the pattern's first step, and Loop on: the round's dice start from Loop's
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
    move x:(r3+$d),x1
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
    move x0,x:(r3+$2)
; --- every tick: the four outputs, low while it is stopped
    move x:(r3+$3),b
    tst b
    move x:(r3+$e),a
    clr a ifeq
    move a,x:$0             ; @out0 Out 1
    move x:(r3+$f),a
    clr a ifeq
    move a,x:$0             ; @out1 Out 2
    move x:(r3+$10),a
    clr a ifeq
    move a,x:$0             ; @out2 Out 3
    move x:(r3+$11),b
    clr b ifeq
    move r3,a
    move x:(r3+$12),x0
    add x0,a
    move a1,r3
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out3 Out 4
