; Frame16 (G1-Mods type 116): an escape frame with sixteen parameters, as a patch carries it.
;   outputs 0 Out 1, 1 Out 2 (silent)
; Which module an instance is, its custom value 0 says (its subtype): the OS then runs that
; variant's code and not this. This is what an instance is until then, and for a subtype this
; build does not have: one X word, no inputs, and the frame's two outputs written with zero, so
; a cable from it carries silence and not what its cell last held.
; Word 0 runs in the previous module's nop slot (no a or b).

    move x:(r3)+,x0         ;       past its one X word
    clr b
    move b,x:$0             ; @out1 Out 2
    nop                     ;       the next module's word 0 goes here
    move b,x:$0             ; @out0 Out 1
