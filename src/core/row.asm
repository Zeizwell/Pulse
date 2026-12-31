; Публичные входы sdk/row.inc. Адреса снимков в окне 0, их видит любой вид.
; Расчёт строки идёт в основном цикле, публикация только в IM1.
GetTrack
    call RowSupported
    ret nz
    ld hl,TrackData
    ld de,TrackData+T_LIST
    ld ix,AyTitle
    ld bc,AyAuthor
    xor a
    ret
RowSupported
    ld a,(Format)
    call IsAY
    jr nz,.bad
    ld a,(TrackData+T_CHANNELS)
    or a
    jr z,.bad
    xor a
    ret
.bad ld a,ERR_DEVICE
    or a
    ret

GetRow
    call RowSupported
    ret nz
    push de
    ld hl,AY_GET_ROW
    call AYCall
    pop de
    ret nz
    ld hl,(RowCopy+R_SERIAL)
    ld b,0
    or a
    sbc hl,de
    jr z,.same
    ld b,ROW_CHANGED
.same
    ld de,(RowCopy+R_SERIAL)
    ld hl,RowCopy
    xor a
    ret

; Публикация из IM1 не должна менять источник или порты DMA в ходе копии.
CopyRow
    ld a,i
    di
    push af
    CoreCopyWords RowFront,RowCopy,RowSize
    pop af
    jp po,.done
    ei
.done
    xor a
    ret
ResetRows
    xor a
    ld hl,RowData
    ld de,RowData+1
    ld bc,RowSize-1
    ld (hl),a
    ldir
    ld a,(TrackData+T_CHANNELS)
    ld (RowData+R_CHANNELS),a
    ld ix,RowData+R_CELLS
    ld de,CELL_SIZE
    ld b,6
.clear
    call ClearCell
    add ix,de
    djnz .clear
    ret
ClearCell
    ld (ix+C_NOTE),NO_FIELD
    ld (ix+C_INSTR),NO_FIELD
    ld (ix+C_ORN),NO_FIELD
    ld (ix+C_ENV),NO_FIELD
    ld (ix+C_VOLUME),NO_FIELD
    ld (ix+C_FLAGS),0
    ld (ix+C_FXCOUNT),0
    ret
CheckEnd
    ; PT2 сообщает конец даже без снимка строки PT3.
    ld a,(Format)
    cp FMT_MOD
    jr z,.read
    cp FMT_XM
    jr z,.read
    cp FMT_S3M
    jr z,.read
    cp FMT_PT2
    jr z,.read
    call RowSupported
    ret nz
.read
    ld hl,(EndCount)
    ld b,0
    push hl
    or a
    sbc hl,de
    pop de
    jr z,.same
    ld b,TRACK_END
.same
    xor a
    ret
