; KnobCV (G1-Mods, frame8's variant 38): a CV that turns a knob. Control rate.
;   input 0 In        output 0 In thru        parameters 0 Knob (68k only), 1 Amount
; The parameter the panel's knob Knob is assigned to (the patch's knob map: Assign on the G1, the
; knobs' window in the editor) follows In, around the value it has: the value in the patch is
; left as it is, and the parameter is given that value and In's share of its range, Amount of it.
; The DSP changes no parameter: it leaves one word for the 68k, which reads it from the OS's main
; loop and gives the parameter its new value as a knob's turn does, without storing it
; (knobcv_poll.s). The word is In times Amount in 127ths of the parameter's range, a whole
; number, -127..127: In at +64 units and Amount at 127 is the whole range up.
; X data (3 words): [0] the word for the 68k, [1] Amount, a fraction, [2] Knob (written by its
; routine; the 68k reads it from the module's record).
; Word 0 runs in the previous module's nop slot (no a or b); no branch lands on the nop or after it.
; What is written after the nop comes from b: the next module's word 0, which runs in between, may
; write any register but a and b.

    move x:$0,y1            ; @in0  y1 = In
    move x:(r3+$1),x0       ;       x0 = Amount
    mpy x0,y1,a             ;       In times Amount: a quarter is the whole range
    asr #$e,a,a             ;       a1 = that in 127ths, rounded down
    move a1,x:(r3)          ;       the word for the 68k
    tfr y1,b                ;       In, kept where the next module's word 0 leaves it
    lua (r3+$3),r3          ;       r3 -> past the data
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 In thru
