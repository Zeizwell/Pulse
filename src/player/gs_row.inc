; Q_GS_ROW: keep the raw Q_ROW ABI intact. Older cards reject #40.
GSRawOnly db 0
GSDecodedRow
    ld a,(Format)
    cp FMT_MOD
    jr z,.classic
    ld a,(GSRawOnly)
    or a
    jr nz,.raw
    call Backend_Query
    or a
    jp z,.ready
    cp ERR_FORMAT
    ret nz
    ld (GSRawOnly),a
.raw
    ld a,Q_ROW
    ld (Request),a
    xor a
    ld (Request+4),a
    call Backend_Query
    or a
    ret nz
    jr .decode
.classic
    ld a,Q_ROW
    ld (Request),a
    call ClassicQuery
    or a
    ret nz
.decode
    ld ix,Reply+4
    ld a,(ReplyLen)
    ld b,a
    ld a,(Format)
    cp FMT_MOD
    jr z,.mod
    ld a,b
    cp 64
    jr nz,.bad
    ld b,12
    ld de,5
.next
    ld a,(Format)
    cp FMT_XM
    ld a,(ix+0)
    jr nz,.s3m
    dec a
    cp 96
    jr nz,.store
    ld a,#fe
    jr .store
.s3m
    cp #fe
    jr nc,.store
    ld c,a
    and 15
    cp 12
    jr nc,.none
    ld a,c
    and #f0
    rrca
    rrca
    ld l,a
    ld a,c
    sub l
    jr .store
.none
    ld a,#ff
.store
    ld (ix+0),a
    add ix,de
    djnz .next
    xor a
    ret
.ready
    ld a,(Request+4)
    cp 2
    ld b,28
    jr z,.size
    ld b,64
.size
    ld a,(ReplyLen)
    cp b
    jr nz,.bad
.ok
    xor a
    ret
.bad
    xor a
    ld (ReplyLen),a
    ld a,ERR_FORMAT
    or a
    ret
.mod
    ld a,b
    cp 20
    jr nz,.bad
    ; Expand four packed cells backwards, without overwriting the source.
    ld ix,Reply+16
    ld iy,Reply+19
    ld b,4
.cell
    ld a,(ix+0)
    and #f0
    ld c,a
    ld a,(ix+2)
    and #f0
    dup 4
    rrca
    edup
    or c
    ld c,a
    ld a,(ix+3)
    ld (iy+4),a
    ld a,(ix+2)
    and 15
    ld (iy+3),a
    ld a,(ix+0)
    and 15
    ld d,a
    ld e,(ix+1)
    ld (iy+2),#ff
    ld (iy+1),c
    call GSPeriodNote
    ld (iy+0),a
    ld de,-4
    add ix,de
    dec de
    add iy,de
    djnz .cell
    ld a,24
    ld (ReplyLen),a
    xor a
    ret

; MOD period 856 = C-1. Fold octaves before looking up the semitone.
GSPeriodNote
    ld a,d
    or e
    ld a,#ff
    ret z
    ld c,0
.scale
    ld hl,441
    or a
    sbc hl,de
    jr c,.find
    sla e
    rl d
    ld a,c
    add a,12
    ld c,a
    cp 96
    jr c,.scale
    ld a,#ff
    ret
.find
    ld hl,.bounds
.loop
    ld a,(hl)
    inc hl
    cp e
    ld a,(hl)
    inc hl
    sbc a,d
    ld a,c
    jr nc,.lower
    cp 96
    ret c
    ld a,#ff
    ret
.lower
    inc c
    jr .loop
.bounds
    dw 832,785,741,699,660,623,588,555,524,494,466,0
