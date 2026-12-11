| hello: a screen of G1-Mods' own in the OS's start message (G1MODS_HELLO=1; tools/g1rom.py).
| The OS's routine ($102C0A in the rack's 3.03, $102C2A in the 3.03b) writes "NORD MODULAR" and "V3.03", waits 500,
| writes the synth's name on the first line and waits 500 again. Its two instructions before
| the name (clr.w (sp) / pea name) are replaced by a jump here; this shows two screens of 600
| each, puts the version's line back, does the two instructions and goes on where they ended.
|   a2 = the OS's routine that writes a line (the text, the line as a word, on the stack),
|   a3 = the version's text, in the routine's frame; both kept by what is called here.
| DELAY, NAME and BACK are marks the build replaces (the OS's addresses, read off the image).
| Position independent. Assembled into hello.m68k (tools/m68kasm.sh).
        .equ    DELAY,  0x5A5A0002
        .equ    NAME,   0x5A5A0004
        .equ    BACK,   0x5A5A0006
        .text
hello:
        clr.w   -(%sp)
        pea     line0(%pc)
        jsr     (%a2)
        addq.l  #6,%sp
        lea     line1(%pc),%a0
        bsr.s   second
        lea     line2(%pc),%a0
        bsr.s   second
        move.w  #1,-(%sp)               | the version's line again, under the name
        move.l  %a3,-(%sp)
        jsr     (%a2)
        addq.l  #6,%sp
        clr.w   (%sp)                   | the two instructions this took the place of
        pea     NAME
        jmp     BACK
second:                                 | a0's text on the second line, for 600
        move.w  #1,-(%sp)
        move.l  %a0,-(%sp)
        jsr     (%a2)
        addq.l  #6,%sp
        pea     600.w
        jsr     DELAY
        addq.l  #4,%sp
        rts
line0:  .asciz  "G1-Mods v4.04   "
line1:  .asciz  "Animatek        "
line2:  .asciz  "+ zombieFredrik "
        .even
