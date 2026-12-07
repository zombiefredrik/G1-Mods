; Swarm (G1-Mods, frame8's variant 17): seven sawtooths spread around one pitch, after Braids' SAW
; SWARM (Mutable Instruments, MIT).
;   inputs 0 Master, 1 Detune CV, 2 HP CV        output 0 Out
;   parameters 0 Pitch, 1 Fine, 2 Detune, 3 HP, 4 Drive, 5 Level, 6 Clean
; Audio rate. A slave oscillator: Master brings the master's increment (a MasterOsc's; E4's,
; 329.6 Hz, when nothing is plugged in), Pitch and Fine are a ratio to it (their routines send
; 2^((v - 64) / 12) as 8.16 and 2^((v - 64) / 1200) / 2, so the code only multiplies).
; Seven phases, each the whole word (one period -1..1, wrapping by itself): saw i runs at
; inc + (i - 3) delta, delta = inc * 0.047 * d^2 (d = Detune + 4 * its CV, 0..1: up to 0.8 of a
; semitone a step). Their sum / 8 goes through an overdrive, x = s (1 + 15 Drive) held to -1..1,
; out = 2 x (0.75 - x^2 / 4), and a state variable highpass whose cutoff follows the pitch:
; f = (inc * 64) (0.0245 + 2 h^2), h = HP + 4 * its CV, from a quarter of the note to ten times
; it. Then Level, at an oscillator's level (a quarter of the word).
; Clean (not 0): the seven saws are summed as squares, and the sum's difference from the sample
; before, divided by 2 inc, is the sum of seven band-limited saws (a differentiated parabolic
; wave, all seven wraps at once; the detune makes their levels differ by up to 14 %).
; X data (27 words): [0] Pitch's ratio, [1] Fine's, [2] Detune, [3] HP, [4] Drive, [5] Level,
; [6] Clean (written by their routines), [7]-[13] the seven phases, [14] the lowpass, [15] the
; bandpass, [16] and [17] the last sum of squares (48 bits), [18] the increment, [19] delta,
; [20] the highpass's f, [21] a word to use, [22] 0.047, [23] 0.0245, [24] 1 ($7FFFFF), [25]
; 0.75, [26] 27.
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop slot or
; after it. r2 walks the phases.

    move x:$0,x0            ; @in0  x0 = the master's increment
    move x:(r3),y0          ;       Pitch's ratio
    mpy y0,x0,a
    asl #$6,a,a
    move a,x0
    move x:(r3+$1),y0       ;       Fine's, halved
    mpy y0,x0,a
    asl a
    move a,x:(r3+$12)
    move a,x0               ;       x0 = inc
; --- delta = inc * 0.047 * d^2, d = Detune + 4 CV in 0..1
    move x:$0,y1            ; @in1  y1 = Detune CV
    move y1,b
    asl #$2,b,b
    tst b
    clr b iflt              ;       below 0: 0
    move x:(r3+$2),a        ;       Detune
    add b,a
    move x:(r3+$18),x1      ;       1
    cmp x1,a
    tgt x1,a
    move a,y1
    move a,x1
    mpy y1,x1,a             ;       d^2
    move a,y1
    move x:(r3+$16),x1      ;       0.047
    mpy y1,x1,a
    move a,y1
    mpy x0,y1,a             ;       inc * 0.047 * d^2
    move a,x:(r3+$13)
; --- the highpass's f = (inc * 64) (0.0245 + 2 h^2), h = HP + 4 CV in 0..1; both held to 1
    move x:$0,y0            ; @in2  y0 = HP CV
    move y0,b
    asl #$2,b,b
    tst b
    clr b iflt
    move x:(r3+$3),a        ;       HP
    add b,a
    move x:(r3+$18),x1
    cmp x1,a
    tgt x1,a
    move a,y1
    move a,x1
    mpy y1,x1,a             ;       h^2
    move a,y1
    move x:(r3+$18),x1
    mpy y1,x1,a
    asl a                   ;       2 h^2
    move x:(r3+$17),x1      ;       0.0245
    add x1,a
    move a,y1               ;       held to 1 by the move
    tfr x0,a
    asl #$6,a,a
    move a,x1               ;       inc * 64, held to 1
    mpy y1,x1,a
    move a,x:(r3+$14)
; --- the seven phases: phase i += inc + (i - 3) delta
    move x:(r3+$13),y1      ;       y1 = delta
    tfr x0,a
    sub y1,a
    sub y1,a
    sub y1,a
    move a,x1               ;       x1 = inc - 3 delta
    lua (r3+$7),r2
    move x:(r2),a
    add x1,a
    move a1,x:(r2)+         ;       saw 1 (wraps in a1)
    tfr x1,a
    add y1,a
    move a,x1               ;       the next one's increment
    move x:(r2),a
    add x1,a
    move a1,x:(r2)+         ;       saw 2 (wraps in a1)
    tfr x1,a
    add y1,a
    move a,x1               ;       the next one's increment
    move x:(r2),a
    add x1,a
    move a1,x:(r2)+         ;       saw 3 (wraps in a1)
    tfr x1,a
    add y1,a
    move a,x1               ;       the next one's increment
    move x:(r2),a
    add x1,a
    move a1,x:(r2)+         ;       saw 4 (wraps in a1)
    tfr x1,a
    add y1,a
    move a,x1               ;       the next one's increment
    move x:(r2),a
    add x1,a
    move a1,x:(r2)+         ;       saw 5 (wraps in a1)
    tfr x1,a
    add y1,a
    move a,x1               ;       the next one's increment
    move x:(r2),a
    add x1,a
    move a1,x:(r2)+         ;       saw 6 (wraps in a1)
    tfr x1,a
    add y1,a
    move a,x1               ;       the next one's increment
    move x:(r2),a
    add x1,a
    move a1,x:(r2)+         ;       saw 7
    lua (r3+$7),r2
    clr b
    move x:(r3+$6),a        ;       Clean
    tst a
    move x:(r2)+,x0         ;       the first saw (a move leaves the flags)
    bne clean
; --- as they are: the sum / 8 (b holds -7..7)
    add x0,b x:(r2)+,x0
    add x0,b x:(r2)+,x0
    add x0,b x:(r2)+,x0
    add x0,b x:(r2)+,x0
    add x0,b x:(r2)+,x0
    add x0,b x:(r2)+,x0
    add x0,b
    asr #$3,b,b
    bra drive
clean:
; --- band-limited: S = the sum of squares / 8; (S - the last S) / (2 inc)
    mac x0,x0,b x:(r2)+,x0
    mac x0,x0,b x:(r2)+,x0
    mac x0,x0,b x:(r2)+,x0
    mac x0,x0,b x:(r2)+,x0
    mac x0,x0,b x:(r2)+,x0
    mac x0,x0,b x:(r2)+,x0
    mac x0,x0,b
    asr #$3,b,b             ;       S, under 0.875, in b1:b0
    clr a
    move x:(r3+$10),a1
    move x:(r3+$11),a0      ;       the last S
    move b1,x:(r3+$10)
    move b0,x:(r3+$11)
    sub a,b                 ;       D, under 2 inc either way
    move x:(r3+$12),a
    asl a
    move a,x0               ;       2 inc
    tfr b,a
    abs a
    andi #$fe,ccr
    rep #<$18
    div x0,a                ;       |D| / (2 inc), 24 bits in a0
    move a0,a
    tst b
    bge up
    neg a
up:
    tfr a,b
drive:
; --- the overdrive: x = s (1 + 15 Drive), out = 2 x (0.75 - x^2 / 4)
    move b,x0               ;       s
    move x:(r3+$4),y1       ;       Drive
    mpy x0,y1,a
    move a,x1
    asl #$4,a,a
    add x0,a
    sub x1,a                ;       s + 15 s Drive
    move a,x0               ;       x, held to -1..1
    mpy x0,x0,a
    asr #$2,a,a
    move a,x1
    move x:(r3+$19),a       ;       0.75
    sub x1,a
    move a,y1
    mpy x0,y1,a
    asl a
    move a,x0               ;       x0 = the overdrive's output
; --- the highpass: notch = in - 2 bp; lp += f bp; hp = notch - lp; bp += f hp
    move x:(r3+$14),y1      ;       f
    move x:(r3+$e),x1       ;       lp
    move x:(r3+$f),y0       ;       bp
    tfr x0,a
    sub y0,a
    sub y0,a                ;       notch
    move a,x:(r3+$15)
    tfr x1,a
    mac y1,y0,a             ;       lp
    move a,x1               ;       held
    move x1,x:(r3+$e)
    move x:(r3+$15),a
    sub x1,a                ;       hp
    move a,x0
    tfr y0,b
    mac x0,y1,b             ;       bp
    move b,x:(r3+$f)
    move x:(r3+$5),y1       ;       Level
    mpy x0,y1,a
    asr #$2,a,a             ;       an oscillator's level: a quarter of the word
    tfr a,b
    move r3,a
    move x:(r3+$1a),x0
    add x0,a
    move a1,r3              ;       r3 -> past the data
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 Out
