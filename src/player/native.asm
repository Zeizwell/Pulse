Backend_Poll
    ld a,5
    ld (Request),a
    call Backend_File
    ret nz
    ld a,(NewFormat)
    call IsAY
    jr z,.pt
    ld a,1
    ld (GS_Handle),a
    xor a
    ret
.pt
    ld a,(ReplyLen)
    cp 2
    jr c,.bad
    dec a
    ld c,a
    ld b,0
    ld hl,(Loaded)
    push hl
    add hl,bc
    jr nc,.size
    pop hl
    jr .bad
.size
    ld (Loaded),hl
    ld de,(Length32)
    or a
    sbc hl,de
    pop de
    jr c,.copy
    jr nz,.bad
.copy
    ld hl,(ImageSize)
    add hl,de
    ex de,hl
    ld a,d
    rlca
    rlca
    and 3
    add a,PAGE_AY
    SETPAGE2 a
    inc a
    SETPAGE3 a
    res 6,d
    set 7,d
    ld hl,Reply+1
    ld a,(ReplyLen)
    dec a
    ld c,a
    ld b,0
    ldir
    RESTPAGE3
    RESTPAGE2
    xor a
    ret
.bad ld a,ERR_DISK
    ret
Backend_File
    call Gsc_Detect
    jr nc,PacketFail
    ld hl,Request
    ld de,Reply
    call Gsc_Files
    jr PacketResult
Backend_Query
    call Gsc_Detect
    jr nc,PacketFail
    ld hl,Request
    ld de,Reply
    call Gsc_Player
PacketResult
    jr nc,PacketFail
    ld a,l
    or a
    jr z,PacketFail
    ld (ReplyLen),a
    call Gsc_Close
    ld a,(Reply)
    or a
    ret
PacketFail
    call Gsc_Close
    ld a,ERR_TIMEOUT
    or a
    ret
