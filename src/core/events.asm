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
    ld de,(Length32+2)
    ld a,d
    or e
    jr nz,.ok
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
    ld a,c
    ld (ByteCount),a
    ld a,(Format)
    cp FMT_PSG
    jr z,.psg
    ld de,(AyModule)
    add hl,de
    ld d,PAGE_AY+1
    jr .map
.psg
    ld a,h
    rlca
    rlca
    and 3
    add a,PAGE_MUSIC
    ld d,a
    res 6,h
    set 7,h
.map
    SETPAGE1 PAGE_AY
    SETPAGE2 d
    inc d
    SETPAGE3 d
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

 ; PT2 хранит ноты в #80..#DF, длину пропуска в #20..#5F.
; Сканер пропускает параметры и считает скорость точно по границам строк.
ScanPT2
    ld b,64
.next
    call ScanRead
    cp #e1
    jr nc,.more
    cp #80
    ret nc
    cp #7f
    jr z,.more
    cp #70
    ret z
    jr nc,.two
    cp #60
    jr nc,.more
    cp #20
    jr c,.low
    sub #1f
    ld (ix+3),a
    jr .more
.low
    cp #10
    jr nc,.more
    cp #0f
    jr nz,.fx
    call ScanRead
    ld (ScanSpeed),a
    jr .more
.fx
    cp #0c
    jr z,.more
    cp #0d
    jr nz,.one
    call ScanRead
.two
    call ScanRead
.one
    call ScanRead
.more
    djnz .next
    jp ScanUnknown

; A — код, DE — его адрес, IX — ячейка. Значения команд PT2
; переводим в те же поля, которые использует вид для PT3.
PT2Code
    inc de
    cp #e0
    jr c,.note
    jr nz,.sample
    ld (ix+C_NOTE),NOTE_RELEASE
    ret
.sample
    and 31
    ld (ix+C_INSTR),a
    ret
.note
    cp #80
    jr c,.env
    sub #80
    ld (ix+C_NOTE),a
    ret
.env
    cp #7f
    jp z,EnvOff
    cp #70
    ret z
    jr c,.orn
    and 15
    ld (ix+C_ENV),a
    ld c,a
    ld a,(de)
    ld l,a
    inc de
    ld a,(de)
    ld h,a
    ld b,FX_ENVELOPE
    jp AddFx
.orn
    cp #60
    jr c,.skip
    and 15
    ld (ix+C_ORN),a
    ret
.skip
    cp #20
    jr c,.volume
    sub #1f
    ld b,FX_SKIP
    jp SimpleFx
.volume
    cp #10
    jr c,.effect
    add a,#b0
    jp PT3Code.vol
.effect
    ld b,FX_SPEED
    cp 15
    jr z,.param
    ld b,FX_PORTAMENTO
    cp 13
    jr z,.param
    ld b,FX_SLIDE
    cp 14
    jr z,.param
    cp 12
    jr nz,.noise
    xor a
    jp SimpleFx
.noise
    ld b,FX_NOISE
.param
    ld a,(de)
    jp SimpleFx
