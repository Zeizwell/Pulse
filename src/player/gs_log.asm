; GS console. Keep the two player screens and their raster tables untouched.
GSLogInit
    SETPAGE2 PAGE_FONT
    SETPAGE3 PAGE_GS_LOG_FONT
    ld hl,#8000
    ld de,#c000
    ld bc,256*8
    ldir
    RESTPAGE3
    RESTPAGE2
    SETPAGE3 PAGE_GS_LOG
    ld hl,#c000
    ld b,36
.row
    push bc
    ld d,h
    ld e,1
    ld (hl),' '
    ld bc,127
    ldir
    inc l
    inc e
    ld (hl),#0f
    ld bc,127
    ldir
    inc hl
    pop bc
    djnz .row
    ld hl,.title
    ld de,#c002
    call GSLogText
    ld hl,.legend
    ld de,#c102
    call GSLogText
    ld hl,.labels
    ld de,#c202
    call GSLogText
    ld hl,.columns
    ld de,#c402
    call GSLogText
    RESTPAGE3
    ret
.title db "GS console   HEX   G - return     WC command   WN next byte   WD data   BS busy",0
.legend db "FL flags    DV invalid value",0
.labels db "CMD    BB    B3           Row    Speed    Notes         Volumes       Errors",0
.columns db "FRAME  CMD   STEP   BB    N    B3 bytes       TOTAL",0

GSLogLive
    SETPAGE3 PAGE_GS_LOG
    ld de,#c302
    ld a,(GSLastCmd)
    call GSLogHex
    ld e,9
    ld a,(GSLogBB)
    call GSLogHex
    ld e,15
    call GSLogBytes
    ld e,28
    ld a,(RowOrder)
    call GSLogHex
    ld e,35
    ld a,(TempoSpeed+1)
    call GSLogHex
    ld e,44
    ld hl,GSChannelsCache
    call .channels
    ld e,58
    ld hl,GSChannelsCache+1
    call .channels
    ld e,72
    ld hl,(GSLogErrors)
    call GSLogWord
    RESTPAGE3
    ret
.channels
    ld b,4
.next
    ld a,(hl)
    call GSLogHex
    inc e
    inc hl
    inc hl
    djnz .next
    ret

; The same port read supplies both the caller and the trace.
GSLogRead
    in a,(#b3)
    push hl
    ld hl,GSLogN
    inc (hl)
    ld l,(hl)
    ; Buffer is aligned, only GD and the next three WN bytes are recorded.
    ld (hl),a
    pop hl
    scf
    ret

GSLogNext
    ld bc,0
.wait
    in a,(#bb)
    ld (GSLogBB),a
    bit 7,a
    jr nz,GSLogRead
    dec bc
    ld a,b
    or c
    jr nz,.wait
    ld hl,"WN"
    call GSLogFault
    or a
    ret

; HL = stage. Never write storage or send GS commands from the error path.
GSLogFault
    ld (GSLogStep),hl
    push bc
    push de
    ld hl,(GSLogErrors)
    inc hl
    ld (GSLogErrors),hl
    SETPAGE3 PAGE_GS_LOG
    ld hl,.shift
    call set_ports
    call dma_wait
    ld de,#e302
    ld hl,(SV_FRAMES)
    call GSLogWord
    ld e,9
    ld a,(GSLastCmd)
    call GSLogHex
    ld e,15
    ld hl,(GSLogStep)
    ld a,h
    ld (de),a
    inc e
    ld a,l
    ld (de),a
    ld e,22
    ld a,(GSLogBB)
    call GSLogHex
    ld e,28
    ld a,(GSLogN)
    call GSLogHex
    ld e,33
    call GSLogBytes
    ld e,48
    ld hl,(GSLogErrors)
    call GSLogWord
    RESTPAGE3
    pop de
    pop bc
    ret
.shift
    db #1a,0,#1b,6,#1c,PAGE_GS_LOG
    db #1d,0,#1e,5,#1f,PAGE_GS_LOG
    db #26,45-1,#28,30-1,#27,#31,#ff

GSLogBytes
    ld hl,GSLogN+1
    ld a,(GSLogN)
    ld c,a
    ld b,4
.next
    ld a,c
    or a
    jr z,.blank
    dec c
    ld a,(hl)
    call GSLogHex
    jr .advance
.blank
    ld a,'-'
    ld (de),a
    inc e
    ld (de),a
    inc e
.advance
    inc hl
    inc e
    djnz .next
    ret
GSLogText
    ld a,(hl)
    or a
    ret z
    ld (de),a
    inc hl
    inc e
    jr GSLogText
GSLogWord
    ld a,h
    call GSLogHex
    ld a,l
GSLogHex
    push af
    rrca
    rrca
    rrca
    rrca
    call .digit
    pop af
.digit
    and 15
    add a,#90
    daa
    adc a,#40
    daa
    ld (de),a
    inc e
    ret
GSLogStep dw 0
GSLogErrors dw 0
GSLogBB db 0
    align 256
GSLogN db 0
    ds 4,0
