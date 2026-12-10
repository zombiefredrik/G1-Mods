; Lucy (G1-Mods, frame40's variant 3): Lucy's Gym, a clock that works out: four channels off one
; tempo, each a rate of its own, a shape, swing, a Euclidean pattern and dice. After what the
; clock and modulation modules of the racks do (a tempo, and outputs that divide and multiply
; it, each with a shape of its own); written new for this DSP, no code of anybody's.
;   input 0 Rst (a rising edge starts every channel again)     outputs 0..3 Out 1..4
;   parameters, nine a channel (1, 2, 3, 4): Rate, Wave, Width, Phase, Swing, Steps, Fill, Rot,
;              Prob; then Tempo, Run
; Control rate: a tick is 1/24000 s; two channels a tick, so a channel moves 12,000 times a
; second. A channel keeps its place in a pair of steps as 48 bits, and its step a tick is Tempo's
; word by Rate's, whole numbers both, so the four stay where they started against each other for
; ever. Swing makes the pair's second step start later (and shorter). At each new step the
; pattern goes one place on: Fill of its Steps sound, spread evenly (the count goes Fill up and
; Steps down, a step sounds when the count is under Fill), starting from Rot's place, which the
; knobs' routines work out; then Prob's dice may silence it. Wave is the shape a sounding step
; has: Gate (high for Width of it), Down, Up, Tri, Hump, or Rnd (a random value held).
; X data (98 words):
; [0] Rst as it was, [1] the channel this tick starts with, as its words' number,
; [2] Tempo's word, [3] and 0 while it is stopped, [4] Run, [5] as it was, [6] the starts so far,
; [7] the noise's state, [8] $0343fd: its multiplier, [9] channel 1's output,, [10] 2's,,
; [11] 3's,, [12] 4's, [13] the words of all this data,
; [14] channel 1: Rate, as 48 times its steps a beat,, [15] Phase,,
; [16] its place in a pair of steps, -1..1,, [17] and that place's low word,,
; [18] the start it has seen,, [19] Swing: where the second step starts,,
; [20] 1 / the first step's length,, [21] a quarter of 1 / the second's,,
; [22] which step of the pair it was in,, [23] Steps,, [24] Fill,, [25] the step of the pattern,,
; [26] the pattern's count at Rot's place,, [27] the pattern's count,, [28] Prob,,
; [29] the step's random value,, [30] whether the step sounds,, [31] Wave,, [32] Width,,
; [33] where its output's word is,, [34] where the tick after next starts,
; [35] channel 2: Rate, as 48 times its steps a beat,, [36] Phase,,
; [37] its place in a pair of steps, -1..1,, [38] and that place's low word,,
; [39] the start it has seen,, [40] Swing: where the second step starts,,
; [41] 1 / the first step's length,, [42] a quarter of 1 / the second's,,
; [43] which step of the pair it was in,, [44] Steps,, [45] Fill,, [46] the step of the pattern,,
; [47] the pattern's count at Rot's place,, [48] the pattern's count,, [49] Prob,,
; [50] the step's random value,, [51] whether the step sounds,, [52] Wave,, [53] Width,,
; [54] where its output's word is,, [55] where the tick after next starts,
; [56] channel 3: Rate, as 48 times its steps a beat,, [57] Phase,,
; [58] its place in a pair of steps, -1..1,, [59] and that place's low word,,
; [60] the start it has seen,, [61] Swing: where the second step starts,,
; [62] 1 / the first step's length,, [63] a quarter of 1 / the second's,,
; [64] which step of the pair it was in,, [65] Steps,, [66] Fill,, [67] the step of the pattern,,
; [68] the pattern's count at Rot's place,, [69] the pattern's count,, [70] Prob,,
; [71] the step's random value,, [72] whether the step sounds,, [73] Wave,, [74] Width,,
; [75] where its output's word is,, [76] where the tick after next starts,
; [77] channel 4: Rate, as 48 times its steps a beat,, [78] Phase,,
; [79] its place in a pair of steps, -1..1,, [80] and that place's low word,,
; [81] the start it has seen,, [82] Swing: where the second step starts,,
; [83] 1 / the first step's length,, [84] a quarter of 1 / the second's,,
; [85] which step of the pair it was in,, [86] Steps,, [87] Fill,, [88] the step of the pattern,,
; [89] the pattern's count at Rot's place,, [90] the pattern's count,, [91] Prob,,
; [92] the step's random value,, [93] whether the step sounds,, [94] Wave,, [95] Width,,
; [96] where its output's word is,, [97] where the tick after next starts.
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
; --- a channel (r2 at its words): its place in a pair of steps, two ticks on
    move x:(r3+$3),x0
    move x:(r2)+,y0
    mpy y0,x0,b             ;       Tempo by Rate: 48 bits, so the four never part
    asl #$7,b,b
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
    move #$0,a
    move #$7f,x0
    tlt x0,a                ;       a = this step is one of the pattern's
    move x:(r3+$7),x0
    move x:(r3+$8),x1
    mpy x1,x0,b             ;       the dice: x = x * $0343fd
    asr b
    move b0,x:(r3+$7)
    move b0,x0
    tfr x0,b
    abs b
    move x:(r2)+,x1
    move b,x0               ;       0..1
    move #$7f,y1
    mpy x0,y1,b
    cmp x1,b
    clr a ifge              ;       Prob says no
    move x0,x:(r2)+
    move a1,x:(r2)+
    tfr a,b
    move x0,x1
    bra shapea
samea:
    lua (r2+$6),r2          ;       past the pattern's words
    move x:(r2)+,x1
    move x:(r2)+,b
; --- the step's shape by Wave (y0 how far into the step, x1 its random value, b whether it sounds)
shapea:
    move x:(r2)+,a
    move x:(r2)+,x0
    tst a
    beq gatea
    move #$1,y1
    sub y1,a
    beq downa
    sub y1,a
    beq upa
    sub y1,a
    beq tria
    sub y1,a
    beq humpa
    tfr x1,a                ;       5 Rnd: the step's random value, held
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
humpa:
    move #$7f,a             ;       4 Hump: 4 y (1 - y)
    sub y0,a
    move a,x0
    mpy y0,x0,a
    asl #$2,a,a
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

    move x:(r2)+,x0         ;       (the second of the tick says where the next one starts)
; --- a channel (r2 at its words): its place in a pair of steps, two ticks on
    move x:(r3+$3),x0
    move x:(r2)+,y0
    mpy y0,x0,b             ;       Tempo by Rate: 48 bits, so the four never part
    asl #$7,b,b
    move x:(r2)+,x1
    move r2,r1
    move x:(r2)+,a
    move x:(r2)+,a0
    add b,a
    move x:(r2)+,b
    move x:(r3+$6),x0
    cmp x0,b
    beq goingb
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
    bra placedb
goingb:
    move a1,x:(r1)+         ;       wrapped: a pair is -1..1
    move a0,x:(r1)+
placedb:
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
    blt firstb
    move a,x0
    mpy x0,y1,a             ;       the second step: (p - SP) / (1 - SP)
    move #$7f,b
    bra whichb
firstb:
    tfr x0,b
    move #$80,x0
    sub x0,b                ;       the first: (p + 1) / (1 + SP)
    asr b
    asr b
    move b,x0
    mpy y0,x0,a
    clr b
whichb:
    asl #$2,a,a
    move a,y0               ;       y0: how far into the step, 0..1
    move x:(r2),x1         ;       the step it was in,
    cmp x1,b
    move b1,x:(r2)+         ;       and is in now
    beq sameb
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
    move #$0,a
    move #$7f,x0
    tlt x0,a                ;       a = this step is one of the pattern's
    move x:(r3+$7),x0
    move x:(r3+$8),x1
    mpy x1,x0,b             ;       the dice: x = x * $0343fd
    asr b
    move b0,x:(r3+$7)
    move b0,x0
    tfr x0,b
    abs b
    move x:(r2)+,x1
    move b,x0               ;       0..1
    move #$7f,y1
    mpy x0,y1,b
    cmp x1,b
    clr a ifge              ;       Prob says no
    move x0,x:(r2)+
    move a1,x:(r2)+
    tfr a,b
    move x0,x1
    bra shapeb
sameb:
    lua (r2+$6),r2          ;       past the pattern's words
    move x:(r2)+,x1
    move x:(r2)+,b
; --- the step's shape by Wave (y0 how far into the step, x1 its random value, b whether it sounds)
shapeb:
    move x:(r2)+,a
    move x:(r2)+,x0
    tst a
    beq gateb
    move #$1,y1
    sub y1,a
    beq downb
    sub y1,a
    beq upb
    sub y1,a
    beq trib
    sub y1,a
    beq humpb
    tfr x1,a                ;       5 Rnd: the step's random value, held
    bra levelb
gateb:
    tfr y0,a                ;       0 Gate: high for Width of the step
    cmp x0,a
    move #$0,a
    move #$7f,x0
    tlt x0,a
    bra levelb
downb:
    move #$7f,a             ;       1 Down: from the top to 0
    sub y0,a
    bra levelb
upb:
    tfr y0,a                ;       2 Up
    bra levelb
trib:
    tfr y0,a                ;       3 Tri: 1 - |2 y - 1|
    asl a
    move #$80,x0
    add x0,a
    abs a
    neg a
    move #$7f,x0
    add x0,a
    bra levelb
humpb:
    move #$7f,a             ;       4 Hump: 4 y (1 - y)
    sub y0,a
    move a,x0
    mpy y0,x0,a
    asl #$2,a,a
levelb:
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
