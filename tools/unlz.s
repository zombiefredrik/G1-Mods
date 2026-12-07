| unlz: unpacks the package at boot (tools/lz.py packs it). Called by the bootstrap with
|   a0 = the packed bytes (in the flash), a1 = where they go (RUN), a2 = a1 + unpacked length.
| Format (tools/lz.py): bytes with the control bits among them; a control byte is taken where the
| first of its bits is needed and gives them high first. Bit 0: a literal, the next byte. Bit 1: a
| match: G(high), the byte low, G(length - 1); distance - 1 = (high - 1) << 8 | low; copy `length`
| bytes (2 and up) from `distance` bytes back in what is already unpacked (they may overlap).
| G(n): n's bits below its top one, each after a 1 bit, then a 0 bit.
| d1 holds the control bits left, above a 1 that marks their end: it is empty when a shift leaves 0.
| Position independent; d0-d1/a0-a1 are the caller's to lose, the rest is kept.
| Assembled into tools/unlz.m68k, which g1rom.py puts into the bootstrap (tools/m68kasm.sh, or
| the same GNU as without Docker: m68k-elf-as -mcpu=cpu32, then objcopy -O binary -j .text).

unlz:
        movem.l %d2/%a3,-(%sp)
        moveq   #-128,%d1               | no control bits yet
loop:
        cmpa.l  %a2,%a1
        bcc.s   done
        bsr.s   getbit
        bcs.s   match
        move.b  (%a0)+,(%a1)+           | a literal
        bra.s   loop
match:
        bsr.s   gamma                   | high
        move.w  %d0,%d2
        subq.w  #1,%d2
        lsl.w   #8,%d2
        move.b  (%a0)+,%d2              | d2 = distance - 1
        bsr.s   gamma                   | d0 = length - 1
        movea.l %a1,%a3
        suba.w  %d2,%a3
        subq.l  #1,%a3
copy:
        move.b  (%a3)+,(%a1)+
        dbra    %d0,copy
        bra.s   loop
done:
        movem.l (%sp)+,%d2/%a3
        rts
gamma:                                  | d0 = G
        moveq   #1,%d0
more:
        bsr.s   getbit
        bcc.s   gdone
        bsr.s   getbit
        addx.w  %d0,%d0
        bra.s   more
gdone:
        rts
getbit:                                 | the carry (and X) = the next control bit
        add.b   %d1,%d1
        bne.s   got
        move.b  (%a0)+,%d1              | the next control byte
        addx.b  %d1,%d1                 | its top bit out, the mark in below
got:
        rts
