; Окно 3 = PAGE_SPRITE. Сборка при Tr_Init, середина рамок прозрачна.
; В строках 24..39 используем только первые 144 байта, мышь в конце строки.
BuildEdges
    ld hl,#d800
    ld a,16
.clear
    push hl
    ld d,h
    ld e,1
    ld (hl),0
    ld bc,143
    ldir
    pop hl
    inc h
    dec a
    jr nz,.clear

    ld ix,EdgeRects
.next
    ld l,(ix+0)
    ld h,(ix+1)
    ld a,h
    or a
    ret z
    ld a,(ix+4)
    call .line
    ld b,(ix+3)
    ld a,(ix+4)
    and #f0
    ld d,a
    ld a,(ix+5)
    and #0f
    ld e,a
.side
    inc h
    ld (hl),d
    ld a,l
    add a,(ix+2)
    ld l,a
    ld (hl),e
    ld l,(ix+0)
    djnz .side
    inc h
    ld a,(ix+5)
    call .line
    ld de,6
    add ix,de
    jr .next
.line
    push hl
    ld d,h
    ld e,l
    inc e
    ld (hl),a
    ld b,0
    ld c,(ix+2)
    ldir
    pop hl
    ret

; Адрес в атласе, ширина в байтах минус один, число внутренних
; строк, верх/лево, низ/право. Каждая запись описывает один контур.
EdgeRects
    dw #d800
    db 47,7,EdgeShade,EdgeInset
    dup 2,i
    dw #d830+i*48
    db 17,8,EdgeLight-i*(EdgeLight-EdgeShade),EdgeShade+i*(EdgeLight-EdgeShade)
    dw #d844+i*48
    db 27,8,EdgeLight-i*(EdgeLight-EdgeShade),EdgeShade+i*(EdgeLight-EdgeShade)
    edup
    dw 0
