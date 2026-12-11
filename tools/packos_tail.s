| packos, the tail (tools/packos.py): runs high in RAM, the packed OS below it at PACKED, and
| tools/unlz.m68k right after it (packos.py puts it there). Unpacks the OS to $100000, clears
| RAM from its end to XDST and puts XLEN bytes there (none: XDST is the OS's end), copies its
| last instructions to FIN (in the first bytes the OS's stack takes), where they clear the packed
| OS and all of this, and starts the OS as the boot ROM does. d3-d7/a4-a6 are left as they came.
| Assembled into tools/packos_tail.m68k (m68k-elf-as -mcpu=cpu32, objcopy -O binary -j .text).
        .equ    PACKED, 0x5A5A0002
        .equ    OSEND,  0x5A5A0004
        .equ    FIN,    0x5A5A0006
        .equ    TOP,    0x5A5A0008
        .equ    XDST,   0x5A5A000E
        .equ    XLEN,   0x5A5A0010
        .ifndef UNLZLEN                 | --defsym UNLZLEN=n: an unpacker of another length (unlz_leds)
        .equ    UNLZLEN, 74             | tools/unlz.m68k's length
        .endif
        .text
        movea.l #PACKED,%a0
        movea.l #0x100000,%a1
        movea.l #OSEND,%a2
        bsr.w   unlz
        movea.l #OSEND,%a0              | what the boot ROM left after the OS: cleared up to XDST,
        movea.l #XDST,%a1               | and XLEN bytes put there (the bytes after unlz: a bootstrap
3:      cmpa.l  %a1,%a0                 | that has to be in RAM past the OS's end)
        bcc.s   4f
        clr.w   (%a0)+
        bra.s   3b
4:      lea     unlz+UNLZLEN(%pc),%a0
        move.l  #XLEN,%d0
5:      subq.l  #2,%d0
        bcs.s   6f
        move.w  (%a0)+,(%a1)+
        bra.s   5b
6:      lea     last(%pc),%a0
        movea.l #FIN,%a1
        moveq   #(lastend-last)/2-1,%d0
1:      move.w  (%a0)+,(%a1)+
        dbra    %d0,1b
        jmp     FIN
last:
        movea.l #PACKED,%a0
2:      clr.w   (%a0)+
        cmpa.l  #TOP,%a0
        bcs.s   2b
        jmp     0x100000
lastend:
unlz:
