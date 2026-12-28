; Стартовая диагностика. Ядро уже завершило Backend_Detect до VIEW_INIT.
; Экран не трогает порты звука. В простое не меняет видеопамять.
    if DebugInit
DiagTick
    call Pulse_Key
    ret z
    bit 7,c
    ret nz
    cp HK_RESCAN                 ; R, повторное обнаружение до монтирования SD
    jr z,.retry
    cp HK_ACCEPT
    jr z,.go
    cp HK_PAUSE
    ret nz
.go xor a
    ld (DiagActive),a
    jp OpenPlayer
.retry
    call Pulse_Probe
    ret nz
DiagOpen
    ld a,1
    ld (DiagActive),a
    ld a,(BackPage)
    SETPAGE3 a
    xor a
    ld hl,TextBase
    ld de,TextBase+1
    ld bc,TextBytes-1
    ld (hl),a
    ldir
    ld hl,Logo
    ld de,DiagLogoAt
    ld c,InkDiagAccent
    call PutStr
    ld hl,DiagHeading
    ld de,DiagTitleAt
    ld c,InkDiagText
    call PutStr
    ld hl,DiagLabels
.labels
    ld a,(hl)
    or a
    jr z,.gs
    ld d,a
    ld e,DiagLabelX
    inc hl
    ld c,InkDiagLabel
    call PutStr
    inc hl
    jr .labels
.gs
    call Pulse_GSInfo
    ld de,DiagGSAt
    jp nz,.none
    ld hl,Classic
    ld a,b
    cp GS_TRINITY
    jr nz,.neo
    ld hl,Trinity
    jr .name
.neo
    cp GS_CLASSIC
    jr nz,.name
    ld a,(GS_RomText)
    or a
    jr z,.name
    ld hl,GS_RomText
.name
    ld c,InkDiagValue
    call PutStr
    ld de,DiagTotalAt
    ld hl,GS_Total
    ld a,(GS_MemFlags)
    bit 0,a
    call DiagMemory
    ld de,DiagFreeAt
    ld hl,GS_Free
    ld a,(GS_MemFlags)
    bit 1,a
    call DiagMemory
    ld de,DiagPageAt
    ld a,(GS_LastPage)
    ld c,InkDiagValue
    call ThreeDigits
    ld a,(GS_Kind)
    cp GS_TRINITY
    jr nz,.ay
    ld de,DiagApiAt
    ld a,(GS_Ver)
    call ThreeDigits
    ld a,'/'
    call PutCh
    ld hl,(GS_Ver+1)
    call DiagNumber
    ld de,DiagSDAt
    ld a,(Caps)
    bit 2,a
    call DiagFlag
    ld de,DiagPlayerAt
    ld a,(Caps)
    bit 3,a
    call DiagFlag
    jr .ay
.none
    call DiagMissing
.ay
    ld de,DiagConfigAt
    ld a,(Caps)
    bit 4,a
    jr z,.noAY
    ld hl,DiagSingle
    bit 5,a
    jr z,.count
    ld hl,DiagDual
.count
    ld c,InkDiagValue
    call PutStr
    ld de,DiagFirstAt
    ld a,(AY_Profile)
    ld hl,AY_FX_Ver
    call DiagChip
    ld a,(Caps)
    bit 5,a
    jr z,.done
    ld de,DiagSecondAt
    ld a,(AY_Profile)
    rrca
    rrca
    rrca
    rrca
    ld hl,AY_FX_Ver+1
    call DiagChip
    jr .done
.noAY
    call DiagMissing
.done
    ld de,DiagNoteAt
    ld hl,DiagNote
    ld c,InkDiagText
    call PutStr
    ld de,DiagKeysAt
    ld hl,DiagKeys
    ld c,InkDiagAccent
    call PutStr
    RESTPAGE3
    ld a,(BackPage)
    jp Pulse_Present

DiagChip
    push hl
    ld c,InkDiagValue
    call PutPSG
    pop hl
    ld e,DiagFxX
    ld a,(hl)
    or a
    jp z,DiagMissing
    push af
    ld hl,DiagVersion
    call PutStr
    pop af
    jp ThreeDigits
DiagFlag
    jr z,DiagMissing
    ld hl,DiagYes
    ld c,InkDiagValue
    jp PutStr
    endif
DiagMissing
    ld hl,DiagNo
    ld c,InkDiagText
    jp PutStr

; HL -> LE24, NZ достоверно. Для показа отбросить младшие 10 бит.
; В SDK по-прежнему доступны точные значения в байтах.
DiagMemory
    jp z,DiagMissing
    ld c,InkDiagValue
; C задаёт цвет числа и единиц измерения, Z — нет данных.
MemoryText
    jr nz,.known
    ld hl,DiagNo
    jp PutStr
.known
    inc hl
    ld a,(hl)
    inc hl
    ld h,(hl)
    ld l,a
    dup 2
    srl h
    rr l
    edup
    call NumberText
    ld hl,DiagUnit
    jp PutStr
; HL=0..65535, DE адрес текста. Пропуск старших нулей.
DiagNumber
    ld c,InkDiagValue
NumberText
    ld b,0
    ld ix,DiagPowers
.next
    push de
    ld e,(ix+0)
    ld d,(ix+1)
    inc ix
    inc ix
    ld a,'0'-1
.sub
    inc a
    or a
    sbc hl,de
    jr nc,.sub
    add hl,de
    pop de
    cp '0'
    jr nz,.put
    bit 0,b
    jr nz,.put
    ld a,(ix+0)
    or (ix+1)
    jr nz,.next
    ld a,'0'
.put
    ld b,1
    call PutCh
    ld a,(ix+0)
    or (ix+1)
    jr nz,.next
    ret
DiagPowers dw 10000,1000,100,10,1,0
