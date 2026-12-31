; During synchronous directory calls the main loop cannot run PlayerPump.
; Publish the next PT3 packet from the frame IRQ until we return.
Mount
    ld hl,MountImpl
    jr Browse
EnterDir
    ld l,a
    ld h,0
EnterDir16
    ld (DirTarget),hl
    ld hl,EnterImpl
Browse
    ld e,a
    ld a,(PlayState)
    cp PS_LOADING
    jr z,.busy
    push de
    push hl
    call PlayerPump
    pop hl
    pop de
    ld a,1
    ld (DirIO),a
    ld a,e
    call .run
    push af
    xor a
    ld (DirIO),a
    pop af
    ret
.run
    jp (hl)
.busy
    ld a,ERR_BUSY
    scf
    ret
MountImpl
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
    ld hl,0
    ld (DirTotal),hl
    ld (FolderCount),hl
    call Disk_Mount
    jp nz,DiskError
    call Disk_Root
    jp c,DiskError
    ld a,(Source)
    inc a
    ld hl,Mounted
    or (hl)
    ld (hl),a
    jp Catalog

EnterImpl
    ld hl,(DirTarget)
    ld a,l
    ld (Selected),a
    call GetEntry16
    jp c,DiskError
    ld a,(hl)
    or a
    jp nz,DiskError
    ld a,(Source)
    cp 2
    jp z,NativeEnter
    call FindEntry
    jp c,DiskError
    call Disk_Enter
    jp c,DiskError
    jp Catalog
    include "src/core/catalog.asm"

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
NativeGetEntry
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
    jp Disk_Find

; Расширение последней части имени, без учёта регистра.
DetectFormat
    ld hl,EntryBuf+1
DetectName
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
    cp FMT_LAST+1
    ret c
    ld a,FMT_SNDH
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
ExtNames db "PT3",0,"MOD",0,"XM",0,"S3M",0,"PT2",0,"FTC",0,"STC",0,"ASC",0,"STP",0,"SQT",0,"AS0",0,"PT1",0,"PSC",0,"PSM",0,"FXM",0,"VTX",0,"YM",0,"PSG",0,"SND",0,"SNDH",0,0

LoadFile
    ld b,0
    jr StartLoad
BeginLoad
    ld b,1
StartLoad
    ld l,a
    ld h,0
    jr StartLoad16
BeginLoad16
    ld b,1
StartLoad16
    ld a,l
    ld (Selected),a
    ld a,b
    ld (AsyncLoad),a
    call GetEntry16
    jp c,DiskError
    ld a,(hl)
    cp #10
    jp nz,DiskError
    ld a,LoadExt
    ld (LoadStage),a
    call DetectFormat
    or a
    jr nz,.type
    ld a,ERR_FORMAT
    ret
.type
    ld (NewFormat),a
    xor a
    ld (LoadStage),a
    ld a,(NewFormat)
    cp FMT_SNDH
    jr nz,.normal
    ld a,(Source)
    cp 2
    ld a,ERR_DEVICE
    ret z
    ld b,CAP_TRIN_AY
    jr .gs
.normal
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
    ld hl,SndRelease
    call Backend_Call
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
    ld hl,0
    ld (Loaded),hl
    ld (Loaded+2),hl
.read
    ld a,(ReadPage)
    SETPAGE3 a
    ld hl,#c000
    ld b,32
    call Disk_Read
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
    jr z,.finish
    ld a,(AsyncLoad)
    or a
    jr z,.read
    ld hl,Loaded+1
    ld a,(hl)
    add a,#40
    ld (hl),a
    inc hl
    jr nc,.yield
    inc (hl)
.yield
    ld a,PS_LOADING
    ld (PlayState),a
    jp PollLoad.ok
.finish
    xor a
    ld (PlayState),a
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
    xor a
    ld (PlayState),a
    ld a,(StreamOpen)
    or a
    ld hl,StreamAbort
    call nz,Backend_Call
    pop af
    ret
