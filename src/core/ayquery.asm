; Снимок регистров и формы R13 принадлежат одному тику.
; Во время растровых подмен нельзя закрывать IRQ на всю передачу DMA.
ReadAY
    ld a,(Format)
    call IsAY
    ld a,ERR_DEVICE
    ret nz
    ld a,(RasterActive)
    or a
    jr z,.dma
.snapshot
    ld a,(SV_FRAMES)
    ld hl,AyData
    ld de,Reply
    ld bc,AyDataSize
    ldir
    ld de,(AyShapes)
    ld ix,RowFront
    ld hl,SV_FRAMES
    cp (hl)
    jr nz,.snapshot          ; кадровый IM1 опубликовал следующий тик
    jr .done
.dma
    ld a,i
    di
    push af
    CoreCopyWords AyData,Reply,AyDataSize
    ld de,(AyShapes)
    ld ix,RowFront
    pop af
    jp po,.done
    ei
.done
    ld hl,Reply
    ld b,AyDataSize
    xor a
    ret
AYPosition
    call ReadAY
    ld a,(Reply+7)
    and 1
    ld a,ERR_DEVICE
    ret z
    ld a,(Reply+1)
    ld b,a
    ld a,(Reply+3)
    ld c,a
    ld a,(Reply+4)
    ld d,a
    ld e,0
    xor a
    ret
; Поле фиксированной ширины. B — размер, HL — источник, DE — буфер.
; Оставляем внутренние пробелы, обрезаем края и останавливаемся на NUL.
AYText
    ld c,0
.next
    ld a,(hl)
    inc hl
    or a
    jr z,.finish
    cp 33
    jr c,.space
    cp 127
    jr nz,.put
.space
    ld a,c
    or a
    jr z,.skip
    ld a,32
.put
    ld (de),a
    inc de
    inc c
.skip
    djnz .next
.finish
    ld a,c
    or a
    jr z,.end
    dec de
    ld a,(de)
    dec c
    cp 32
    jr z,.finish
    inc de
.end
    xor a
    ld (de),a
    ret

; HL — начало подписи, DE — граница заголовка, C — длина блока.
AYHasRoom
    push hl
    ld b,0
    add hl,bc
    jr c,.bad
    ex de,hl
    sbc hl,de
    pop hl
    ret
.bad
    pop hl
    ret
AYMatch
    ld a,(de)
    cp (hl)
    ret nz
    inc de
    inc hl
    djnz AYMatch
    ret

AYStpTitle
    ld c,53
    call AYHasRoom
    jr c,AYNoText
    ld de,.signature
    ld b,28
    call AYMatch
    jr nz,AYNoText
    ld de,AyTitle
    ld b,25
    jp AYText
.signature db "KSA SOFTWARE COMPILATION OF "
AYNoText
    xor a
    ret

AYQuery
    ld a,(Request)
    cp Q_NAME
    jr nz,.info
    ld hl,AyTitle
    ld a,(hl)
    or a
    jr nz,.title
    ld hl,Title
.title
    push hl
    ld b,0
.next
    ld a,(hl)
    or a
    jr z,.done
    inc hl
    inc b
    ld a,b
    cp 63
    jr c,.next
.done
    pop hl
    xor a
    ret
.info
    cp Q_INFO
    jr z,.read
    cp Q_LEVELS
    jr z,.read
    ld a,ERR_DEVICE
    or a
    ret
.read
    ld hl,AY_QUERY
    call AYCall
    ld hl,Reply
    ld b,AyDataSize
    ret
ResetAY
    xor a
    ld hl,AyEvents
    ld de,AyEvents+1
    ld bc,6*AyEventSize-1
    ld (hl),a
    ldir
    ld hl,AyEvents+EventNote
    ld de,AyEventSize
    ld b,6
.init
    ld (hl),#ff
    add hl,de
    djnz .init
    ld hl,AyData
    ld de,AyData+1
    ld bc,AyShapes+2-AyData-1
    ld (hl),a
    ldir
    ld (AyTitle),a
    ld (AyAuthor),a
    ld hl,AyNotes
    ld b,6
.clear
    ld (hl),#ff
    inc hl
    inc hl
    djnz .clear
    ret
