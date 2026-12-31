
FileCall
    ld (Request),a
    ld hl,Backend_File
    jp Backend_Call
NativeMount
    ld a,(Caps)
    and CAP_TRIN_SD
    ld a,ERR_DEVICE
    ret z
    ld a,2
    ld (Source),a
    ld hl,Mounted
    res 2,(hl)
    ld a,1
    jr NativeList
NativeEnter
    call PickID
    ld a,3
NativeList
    ld hl,0
    ld (FolderCount),hl
    ld hl,DirCount
    ld (hl),0
    call FileCall
    ret nz
    ld a,(ReplyLen)
    cp 2
    jp nz,DiskError
    ld hl,Mounted
    set 2,(hl)
    ld a,(Reply+1)
    or a
    jr z,.next
    ld hl,ParentEntry
    ld de,0
    call AddEntry
.next
    ld a,2
    call FileCall
    ret nz
    ld a,(ReplyLen)
    cp 1
    jr z,.end
    cp 64
    jp nz,DiskError
    ld a,(DirCount)
    cp DirMax
    ld a,ERR_FULL
    ret nc
    ld de,(Reply+1)
    ld hl,Reply+3
    call AddEntry
    jr .next
.end xor a
    ret
ParentEntry db 0,"..",0
    ds 57,0
IDPtr
    ld l,a
    ld h,0
    add hl,hl
    ld de,IDs
    add hl,de
    ret
PickID
    ld a,(Selected)
    call IDPtr
    ld e,(hl)
    inc hl
    ld d,(hl)
    ld (Request+1),de
    ret
AddEntry
    push hl
    ld a,(hl)
    or a
    call z,CountFolder
    push de
    ld a,(DirCount)
    call IDPtr
    pop de
    ld (hl),e
    inc hl
    ld (hl),d
    ld a,(DirCount)
    call EntryPtr
    ex de,hl
    pop hl
    SETPAGE3 PAGE_CORE3
    ld bc,61
    ldir
    xor a
    ld (de),a
    inc de
    ld (de),a
    inc de
    ld (de),a
    RESTPAGE3
    ld hl,DirCount
    inc (hl)
    ret

NativeLoad
    call PickID
    ld a,(NewFormat)
    call IsAY
    ld a,4
    jr nz,.start
    ld a,7
.start
    call FileCall
    ret nz
    ld a,(ReplyLen)
    cp 5
    jr z,.valid
    ld a,ERR_DISK
    jp PollLoad.failed
.valid
    ld hl,Reply+1
    ld de,Length32
    ld bc,4
    ldir
    xor a
    ld (Format),a
    ld hl,0
    ld (Loaded),hl
    ld (Loaded+2),hl
    ld a,(NewFormat)
    call IsAY
    jr nz,.prepared
    call AYPrepare
    jp nz,PollLoad.failed
.prepared
    ld a,PS_LOADING
    ld (PlayState),a
    ld a,(AsyncLoad)
    or a
    jr z,.sync
    xor a
    ret
.sync
    call PollLoad
    ret nz
    ld a,(PlayState)
    cp PS_LOADING
    jr z,.sync
    xor a
    ret
CancelLoad
    xor a
    ld (PlayState),a
    ld a,(Source)
    cp 2
    jr z,.native
    xor a
    jp StartLoad16.fail
.native
    ld a,6
    jp FileCall
PollLoad
    ld a,(PlayState)
    cp PS_LOADING
    ld a,ERR_STATE
    ret nz
    ld a,(Source)
    cp 2
    jp nz,StartLoad16.read
    ld a,(SV_FRAMES)
    ld (PollFrame),a
    ld a,32
    ld (PollBudget),a
.packet
    ld hl,Backend_Poll
    call Backend_Call
    jr nz,.failed
    ld a,(NewFormat)
    call IsAY
    jr z,.pt
    ld a,(ReplyLen)
    cp 10
    jr nz,.bad
    ld hl,Reply+2
    ld de,Loaded
    ld bc,4
    ldir
    ld a,(Reply+1)
    or a
    jr nz,.ok
    jr .ready
.pt
    ld hl,(Loaded)
    ld de,(Length32)
    or a
    sbc hl,de
    jr z,.finish
    ld a,(SV_FRAMES)
    ld hl,PollFrame
    cp (hl)
    jr nz,.ok
    ld hl,PollBudget
    dec (hl)
    jr nz,.packet
    jr .ok
.finish
    ld hl,Backend_Load
    call Backend_Call
    jr nz,.failed
.ready
    ld a,(NewFormat)
    ld (Format),a
    ld a,PS_READY
    ld (PlayState),a
.ok xor a
    ld hl,Loaded
    ret
.bad ld a,ERR_DISK
.failed
    push af
    call CancelLoad
    pop af
    or a
    ret
Loaded dd 0
