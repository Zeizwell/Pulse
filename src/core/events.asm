EventPointers
    dw AyEvents,AyEvents+64,AyEvents+128,AyEvents+192,AyEvents+256,AyEvents+320
EventPtr
    ld a,c
    add a,a
    ld l,a
    ld h,0
    ld bc,EventPointers
    add hl,bc
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    ret

; HL = смещение в рабочей копии модуля. B = количество байтов (1..64).
; Буфер не пересекается с ответом Pulse_Pattern.
ReadAYBytes
    ld a,(Format)
    call IsAY
    ld a,ERR_DEVICE
    ret nz
    ld a,b
    dec a
    cp 64
    jr nc,.bad
    ld c,b
    ld b,0
    push hl
    add hl,bc
    jr c,.overflow
    ld de,(Length32)
    or a
    sbc hl,de
    jr c,.ok
    jr z,.ok
.overflow
    pop hl
.bad
    ld a,ERR_SIZE
    or a
    ret
.ok
    pop hl
    ld de,(AyModule)
    add hl,de
    ld a,c
    ld (ByteCount),a
    SETPAGE1 PAGE_AY
    SETPAGE2 PAGE_AY+1
    SETPAGE3 PAGE_AY+2
    ld a,(ByteCount)
    ld c,a
    ld b,0
    ld de,ByteBuf
    ldir
    RESTPAGE3
    RESTPAGE2
    RESTPAGE1
    ld hl,ByteBuf
    ld a,(ByteCount)
    ld b,a
    xor a
    ret

ReadPattern
    cp 6
    jr nc,.bad
    ld c,a
    ld a,(Format)
    call IsAY
    jr nz,.bad
    call EventPtr
    ld de,Reply
    ld bc,64
    di
    ldir
    ei
    ld hl,Reply
    ld b,64
    xor a
    ret
.bad ld a,ERR_DEVICE
    or a
    ret

; Событие обновляется при первом коде очередного тика. Пропущенные
; строки не стирают прошлое событие. Полные 32 бита исключают ложный повтор.
RecordByte
    ; C канал, DE адрес кода. Пропустить служебные потоки вне модуля.
    ld hl,(AyModule)
    ex de,hl
    or a
    sbc hl,de
    ret c
    push hl
    ld de,(Length32)
    or a
    sbc hl,de
    pop hl
    ret nc
    ld de,(AyModule)
    add hl,de
    ex de,hl
    push bc
    call EventPtr
    push hl
    push de
    ld de,AyTicks
    ld b,4
.compare
    ld a,(de)
    cp (hl)
    jr nz,.new
    inc de
    inc hl
    djnz .compare
    jr .ready
.new
    ld a,(de)
    ld (hl),a
    inc de
    inc hl
    djnz .new
    ld (hl),0
    inc hl
    ld (hl),#ff
    dec hl
.ready
    pop de
    ld a,(hl)
    cp 19
    jr nc,.full
    inc (hl)
    ld c,a
    ld b,0
    inc hl
    inc hl
    add hl,bc
    ld a,(de)
    ld (hl),a
    push af
    add hl,bc
    ld bc,19
    add hl,bc
    ex de,hl
    ld bc,(AyModule)
    or a
    sbc hl,bc
    ex de,hl
    ld (hl),e
    inc hl
    ld (hl),d
    ld a,(Format)
    add a,a
    ld e,a
    ld d,0
    ld hl,NoteRanges
    add hl,de
    ld b,(hl)
    inc hl
    ld c,(hl)
    pop af
    sub b
    cp c
    pop hl
    pop bc
    ret nc
    ld de,5
    add hl,de
    ld (hl),a
    ld b,0
    ld hl,AyNotes
    add hl,bc
    add hl,bc
    ld (hl),a
    ret
.full
    set 7,(hl)
    pop hl
    pop bc
    ret

; Первое значение ноты и размер диапазона в порядке FMT_*.
NoteRanges
    db 0,0,#50,96,0,0,0,0,0,0,#80,96
    assert $-NoteRanges == 2*(FMT_LAST+1)

; Только PT2. В PT3 журнал ведёт PD_LP2. BC указывает на опкод, IX на структуру канала.
CapturePT
    push af
    push hl
    push de
    push bc
    ld d,b
    ld e,c
    push ix
    pop hl
    ld bc,PTChannels
    ld a,0
.find
    push af
    ld a,(bc)
    cp l
    inc bc
    jr nz,.next
    ld a,(bc)
    cp h
    jr z,.found
.next
    pop af
    inc bc
    inc a
    cp 6
    jr c,.find
    jr .exit
.found
    pop af
    ld c,a
    call RecordByte
.exit
    pop bc
    pop de
    pop hl
    pop af
    ld a,(bc)
    ret
PTChannels
    dw PT.VARS1+PT.VRS.ChanA+12,PT.VARS1+PT.VRS.ChanB+12,PT.VARS1+PT.VRS.ChanC+12
    dw PT.VARS2+PT.VRS.ChanA+12,PT.VARS2+PT.VRS.ChanB+12,PT.VARS2+PT.VRS.ChanC+12
