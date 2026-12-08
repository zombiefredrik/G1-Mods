| packos, the head: the first bytes of an OS image stored packed (tools/packos.py). The boot ROM
| has copied the image to $100000 and jumped here. Moves the blob (the packed OS, then the tail)
| up so that it ends at TOP, and goes to the tail. d0/a0/a1 only: the boot ROM's own copy loop
| leaves nothing in them. The four numbers are put in by packos.py (the marks below).
| Assembled into tools/packos_head.m68k (m68k-elf-as -mcpu=cpu32, objcopy -O binary -j .text).
        .equ    BLOBLEN, 0x5A5A000A
        .equ    TOP,     0x5A5A0008
        .equ    ENTRY,   0x5A5A000C
        .text
        move.w  #0x2700,%sr
        movea.l #0x200000,%sp           | as the OS's own first instructions
        lea     blob(%pc),%a0
        adda.l  #BLOBLEN,%a0
        movea.l #TOP,%a1
        move.l  #BLOBLEN,%d0
1:      move.b  -(%a0),-(%a1)
        subq.l  #1,%d0
        bne.s   1b
        jmp     ENTRY                   | the tail, where it lies now
        .balign 4
blob:
