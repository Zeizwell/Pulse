; В странице #03 до 248 записей по 64 байта. В конце буфер NXTETY.

DiskBusy
    ld a,(PlayState)
    cp PS_LOADING
    jr z,.busy
    ld a,(Format)
    call IsAY
    jr nz,.ok
    ld a,(PlayState)
    cp PS_PLAYING
    jr nz,.ok
.busy ld a,ERR_BUSY
    scf
    ret
.ok xor a
    ret

Mount
    ld e,a
    call DiskBusy
    ret c
    ld a,e
    cp 2
    jp z,NativeMount
    cp DK_DEVS_OK
    jp nc,DiskError
    ld (Source),a
    ld (Dk_Dev),a
    ld hl,Mounted
    or a
    jr nz,.second
    res 0,(hl)
    jr .clear
.second res 1,(hl)
.clear
    xor a
    ld (DirCount),a
    call Disk_Mount
    jp nz,DiskError
    ld ix,DK_SET_ROOT
    call Disk_Call
    jp c,DiskError
    ld a,(Source)
    inc a
    ld hl,Mounted
    or (hl)
    ld (hl),a
    jr Catalog

EnterDir
    ld (Selected),a
    call GetEntry
    jp c,DiskError
    ld a,(hl)
    or a
    jp nz,DiskError
    call DiskBusy
    ret c
    ld a,(Source)
    cp 2
    jp z,NativeEnter
    call FindEntry
    jp c,DiskError
    ld ix,DK_ENTER
    call Disk_Call
    jp c,DiskError
Catalog
    SETPAGE3 PAGE_CORE3
    xor a
    ld (DirCount),a
.next
    ld ix,DK_NEXT
    ld de,DirTemp
    call Disk_Call
    jr c,.error
    jr z,.ok
    cp 1
    jr nz,.error
    ld hl,DirTemp+13
    ld a,(hl)
    cp '.'
    jr nz,.size
    inc hl
    ld a,(hl)
    or a
    jr z,.next
.size
    ; Не обрезать имена, иначе FIND может открыть другой файл.
    ld hl,DirTemp+13
    ld bc,63
    xor a
    cpir
    jr nz,.next
    ld a,(DirCount)
    cp DirMax
    jr nc,.full
    call EntryPtr
    ex de,hl
    ld hl,DirTemp+12
    ld bc,64
    ldir
    ld hl,DirCount
    inc (hl)
    jr .next
.ok RESTPAGE3
    xor a
    ret
.full RESTPAGE3
    ld a,ERR_FULL
    ret
.error RESTPAGE3
DiskError
    ld a,ERR_DISK
    ret

EntryPtr
    ld l,a
    ld h,0
    add hl,hl
    add hl,hl
    add hl,hl
    add hl,hl
    add hl,hl
    add hl,hl
    ld de,#c000
    add hl,de
    ret
GetEntry
    ld hl,DirCount
    cp (hl)
    ccf
    ret c
    call EntryPtr
    SETPAGE3 PAGE_CORE3
    ld de,EntryBuf
    ld bc,64
    ldir
    RESTPAGE3
    ld hl,EntryBuf
    or a
    ret
FindEntry
    ld hl,EntryBuf
    ; NXTETY помечает файл #10, а FIND этим битом помечает каталог.
    ld a,(hl)
    xor #10
    ld (hl),a
    ld ix,DK_FIND+256
    call Disk_Call
    ret c
    ret nz
    scf
    ret

; Расширение последней части имени, без учёта регистра.
DetectFormat
    ld hl,EntryBuf+1
    ld de,0
.loop
    ld a,(hl)
    inc hl
    cp '.'
    jr nz,.skip
    ld d,h
    ld e,l
.skip
    or a
    jr nz,.loop
    ld a,d
    or e
    ret z
    ld hl,ExtNames
    ld b,1
.try
    push de
.cmp
    ld a,(de)
    cp 'a'
    jr c,.same
    cp 'z'+1
    jr nc,.same
    sub 32
.same
    cp (hl)
    jr nz,.bad
    inc de
    inc hl
    or a
    jr nz,.cmp
    pop de
    ld a,b
    ret
.bad
    pop de
.skipExt
    ld a,(hl)
    inc hl
    or a
    jr nz,.skipExt
    inc b
    ld a,(hl)
    or a
    jr nz,.try
    ret
ExtNames db "PT3",0,"MOD",0,"XM",0,"S3M",0,"PT2",0,0

LoadFile
    ld b,0
    jr StartLoad
BeginLoad
    ld b,1
StartLoad
    ld (Selected),a
    ld a,b
    ld (AsyncLoad),a
    ld a,(Selected)
    call GetEntry
    jp c,DiskError
    ld a,(hl)
    cp #10
    jp nz,DiskError
    call DetectFormat
    or a
    jr nz,.type
    ld a,ERR_FORMAT
    ret
.type
    ld (NewFormat),a
    call IsAY
    jr nz,.sample
    ld b,CAP_AY
    jr .gs
.sample ld b,CAP_GS
    cp FMT_MOD
    jr z,.gs
    ld b,CAP_TRIN_GS
.gs ld a,(Caps)
    and b
    jr nz,.load
    ld a,ERR_DEVICE
    ret
.load
    call Stop
    or a
    ret nz
    ld a,(Source)
    cp 2
    jp z,NativeLoad
    call FindEntry
    jp c,DiskError
    ; После FindEntry DE:HL = точная длина. Для чиповой музыки три страницы,
    ; для GS одна переиспользуемая страница до конца потока.
    ld a,d
    or a
    jp nz,.size
    ld a,e
    or h
    or l
    jp z,.size
    ld (Length32),hl
    ld (Length32+2),de
    ld a,(NewFormat)
    call IsAY
    jp z,AYRead

.gsSize
    ld hl,GS_Fits
    call Backend_Call
    or a
    ret nz
.begin
    xor a
    ld (Format),a
    ld (PlayState),a
    ld (StreamOpen),a
    ld a,PAGE_MUSIC
.page ld (ReadPage),a
    ld hl,(Length32)
    ld de,(Length32+2)
    ld a,h
    or l
    jr nz,.nonzero
    dec de
.nonzero
    dec hl
    ld a,h
    and #3f
    ld h,a
    inc hl
    ld (LastBytes),hl
    ld hl,(Length32)
    dec hl
    ld d,0
    ; DE = 1 + ((длина-1) >> 14)
    sla h
    rl e
    rl d
    sla h
    rl e
    rl d
    inc de
    ld (PagesLeft),de
.read
    ld a,(ReadPage)
    SETPAGE3 a
    ld ix,DK_READ
    ld hl,#c000
    ld b,32
    call Disk_Call
    ld d,a
    sbc a,a
    ld e,a
    RESTPAGE3
    ld a,e
    or a
    jr nz,.disk
    ld hl,(PagesLeft)
    dec hl
    ld (PagesLeft),hl
    ld a,h
    or l
    jr z,.last
    ld a,d
    or a
    jr nz,.disk
    ld de,#4000
    jr .block
.last
    ld de,(LastBytes)
.block
    ld (BlockSize),de

.push
    ld hl,GS_Push
    call Backend_Call
    or a
    jr nz,.fail
.next
    ld hl,(PagesLeft)
    ld a,h
    or l
    jr nz,.read
    ld hl,Backend_Load
    call Backend_Call
    or a
    ret nz
    ld a,(NewFormat)
    ld (Format),a
    ld a,PS_READY
    ld (PlayState),a
    xor a
    ret
.size
    ld a,ERR_SIZE
    ret
.disk
    ld a,ERR_DISK
.fail
    push af
    ld a,(StreamOpen)
    or a
    ld hl,GS_End
    call nz,Backend_Call
    pop af
    ret
