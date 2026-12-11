| Lucy's 68k side for Rate and Pulses: how far a pulse of the clock takes a channel.
| A channel's place in a pair of steps is -1..1, and a pulse takes it D = rate / (48 * n) on:
| rate is 48 times the channel's steps a beat (Rate's table), n the pulses a beat (Pulses'
| table). The DSP has D / 64 as 48 bits, two X words: rate * 2^13 / (3 n) and what is left of that
| division as 24 bits more, rounded up, so that the steps that fall on a pulse are there at it
| and not a moment after.
|
| Five routines, entered through the table of offsets this starts with: Rate of channel 1 to 4,
| and Pulses, which writes all four channels' words. Each is a control type's value routine
| (tools/g1rom.py): the request the writer takes at (4,sp) and the value at (8,sp) on entry, and
| the OS's loop that calls it ($10DA00) has the place in a2 (its module at +3) and the section's
| module pointers in a4, so the module's record, with the other knobs' values, is a4's entry.
| The build puts a table after this code (the label `table`): for each channel a word with the
| X word of its DH (DL is the next) and a word with where its Rate's value is in the record;
| then a word with where Pulses' value is.
|
| Position independent. Assembled into lucy_d.m68k (tools/m68kasm.sh).
        .equ    WRITE,  0x10D142        | write(request.l, value.l, X word.w): a value into an X word
        .text
entries:
        .word   rate1-entries, rate2-entries, rate3-entries, rate4-entries, pulses-entries

rate1:  moveq   #0,%d1
        bra.s   rate
rate2:  moveq   #1,%d1
        bra.s   rate
rate3:  moveq   #2,%d1
        bra.s   rate
rate4:  moveq   #3,%d1
rate:   movem.l %d2-%d7/%a2-%a4,-(%sp)  | 36 bytes: the request at (40,sp), the value at (44,sp)
        bsr.s   record
        move.l  44(%sp),%d4             | Rate's value, as it is turned
        lea     table+16(%pc),%a0
        moveq   #0,%d0
        move.w  (%a0),%d0
        moveq   #0,%d5
        move.b  (%a4,%d0.l),%d5         | Pulses' value, from the record
        bsr.s   channel
        bra.s   out

pulses: movem.l %d2-%d7/%a2-%a4,-(%sp)
        bsr.s   record
        move.l  44(%sp),%d5             | Pulses' value, as it is turned
        moveq   #3,%d1
1:      lea     table(%pc),%a0
        moveq   #0,%d0
        move.w  2(%a0,%d1.w*4),%d0
        moveq   #0,%d4
        move.b  (%a4,%d0.l),%d4         | the channel's Rate, from the record
        bsr.s   channel
        dbra    %d1,1b
out:    movem.l (%sp)+,%d2-%d7/%a2-%a4
        rts

| a4 = the module's record, a2 = the request the writer takes (the caller's stack: 4 more here)
record: moveq   #0,%d0
        move.b  3(%a2),%d0
        movea.l (%a4,%d0.l*4),%a4
        movea.l 44(%sp),%a2
        rts

| Channel d1 (0-3) with Rate's value d4 and Pulses' value d5: its two X words written. Keeps
| d1, d5, a2, a4.
channel:
        movem.l %d1/%d5,-(%sp)
        andi.w  #31,%d4
        lea     rates(%pc),%a0
        moveq   #0,%d0
        move.w  (%a0,%d4.w*2),%d0       | rate
        moveq   #13,%d2
        lsl.l   %d2,%d0
        andi.w  #15,%d5
        lea     counts(%pc),%a0
        moveq   #0,%d6
        move.b  (%a0,%d5.w),%d6
        mulu.w  #3,%d6                  | 3 n
        divul.l %d6,%d7:%d0             | d0 = rate * 2^13 / (3 n), d7 what is left
        lea     table(%pc),%a0
        moveq   #0,%d3
        move.w  (%a0,%d1.w*4),%d3       | the X word of DH
        bsr.s   write
        move.l  %d7,%d0
        beq.s   1f                      | nothing left: it is exact
        moveq   #23,%d2
        lsl.l   %d2,%d0
        divul.l %d6,%d7:%d0
        add.l   %d0,%d0
        addq.l  #2,%d0                  | rounded up
        cmpi.l  #0xFFFFFF,%d0
        bls.s   1f
        move.l  #0xFFFFFF,%d0
1:      addq.w  #1,%d3
        bsr.s   write
        movem.l (%sp)+,%d1/%d5
        rts

| d0 into X word d3. Keeps d3, d6, d7.
write:  movem.l %d3/%d6-%d7,-(%sp)
        move.w  %d3,-(%sp)
        move.l  %d0,-(%sp)
        move.l  %a2,-(%sp)
        jsr     WRITE
        lea     10(%sp),%sp
        movem.l (%sp)+,%d3/%d6-%d7
        rts

| Rate: 48 times the steps a beat (/16 to x48)
rates:  .word   3, 4, 6, 8, 12, 16, 24, 32, 48, 72, 96, 144, 192, 288, 384, 576, 768, 1152, 1536, 2304
        .word   2304, 2304, 2304, 2304, 2304, 2304, 2304, 2304, 2304, 2304, 2304, 2304
| Pulses: the pulses a beat
counts: .byte   1, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 96, 96, 96, 96, 96
        .even
table:
