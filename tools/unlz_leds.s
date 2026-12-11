| unlz_leds: tools/unlz.s, with the knobs' LEDs as a bar that fills while it unpacks. For the OS's
| own unpacking only (tools/packos.py with leds=True; G1MODS_HELLO=1): the bar is read off where
| the unpacked bytes go, $10xxxx to $15xxxx, a column of three knobs for each 64 KB.
|   a0 = the packed bytes, a1 = where they go, a2 = a1 + unpacked length (as unlz).
| The panel (G1-Emu's NOTES.md, "The panel"): the LEDs are 4 rows of 8; a row's byte goes to
| $202004, a 0 lights; the low nibble of $202005 says which rows show it (bit 3 = row 0), its
| bits 4-6 choose a row of buttons (a 0 chooses). Knob k (1-18) is row (k-1) mod 3, bit
| 1 + (k-1)/3: the three knob rows chosen at once, one byte lights whole columns, so nothing has
| to take turns. The boot ROM writes both latches itself as it starts, before the OS is entered.
| The bar is put out where a control byte is fetched, about every third item; none of the four
| instructions touches X, which the addx after them takes in.
| Position independent; d0-d1/a0-a1 are the caller's to lose, the rest is kept.
| Assembled into tools/unlz_leds.m68k (tools/m68kasm.sh).

unlz:
        movem.l %d2-%d3/%a3,-(%sp)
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
        movem.l (%sp)+,%d2-%d3/%a3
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
        move.l  %a1,%d3                 | the bar: how far the unpacked bytes have come
        swap    %d3
        andi.w  #7,%d3
        move.b  bar(%pc,%d3.w),0x202004 | the columns lit so far, in the three knob rows
        move.b  #0x7E,0x202005          | rows 0-2 show it; no row of buttons chosen
        addx.b  %d1,%d1                 | its top bit out, the mark in below
got:
        rts
bar:    .byte   0xFD,0xF9,0xF1,0xE1,0xC1,0x81,0x81,0x81
