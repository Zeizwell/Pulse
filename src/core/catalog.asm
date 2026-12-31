; Local SD. Page 3 holds the iterator output, never the driver's scratch.
; Store exactly [flag, name, 0]. No record crosses a page boundary.
; Descriptor = little-endian address, page, cached extension (#FF for folder).
; No rescan of the SD when the view changes filters.
DirCapacity equ 16384
    assert DirCapacity*4 == (PAGE_DIR_FILTER-PAGE_DIR_INDEX)*#4000
    assert DirCapacity*2 == (PAGE_DIR_NAMES-PAGE_DIR_FILTER)*#4000
Catalog
    SETPAGE3 PAGE_CORE3
    ld hl,0
    ld (DirTotal),hl
    ld (FolderCount),hl
    xor a
    ld (DirCount),a
    ld hl,#c000
    ld (DirNamePtr),hl
    ld a,PAGE_DIR_NAMES
    ld (DirNamePage),a
.next
    ld de,DirTemp
    call Disk_Next
    jr c,.error
    jr z,.ok
    cp 1
    jr nz,.error
    ld hl,(DirTemp+13)
    ld de,'.'
    or a
    sbc hl,de
    jr z,.next
    call StoreEntry
    jr c,.full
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

StoreEntry
    ld hl,(DirTotal)
    ld a,h
    cp high DirCapacity
    ccf
    ret c
    ld hl,DirTemp+13
    ld bc,256
    xor a
    cpir
    scf
    ret nz
    ld de,DirTemp+12
    or a
    sbc hl,de
    ld (DirNameLen),hl
    ld de,(DirNamePtr)
    ld a,d
    or a
    jr z,.advance              ; #0000 after filling the page exactly
    add hl,de
    jr nc,.fits
    ld a,h
    or l
    jr z,.fits                 ; terminator at #ffff
.advance
    ld a,(DirNamePage)
    inc a
    cp PAGE_DIR_END
    ccf
    ret c
    ld (DirNamePage),a
    ld hl,#c000
    ld (DirNamePtr),hl
.fits
    ld a,(DirTemp+12)
    or a
    jr nz,.file
    call CountFolder
    ld a,#ff
    jr .kind
.file
    ld hl,DirTemp+13
    call DetectName
.kind
    ld (DirKind),a
    ld hl,DirTemp+12
    ld de,EntryBuf
    ld bc,(DirNameLen)
    ldir
    ld hl,(DirTotal)
    call Descriptor
    SETPAGE3 a
    ld de,(DirNamePtr)
    ld (hl),e
    inc hl
    ld (hl),d
    inc hl
    ld a,(DirNamePage)
    ld (hl),a
    inc hl
    ld a,(DirKind)
    ld (hl),a
    ld a,(DirNamePage)
    SWAPPAGE 3,a
    ld hl,EntryBuf
    ld bc,(DirNameLen)
    ldir
    ld (DirNamePtr),de
    RESTPAGE3
    ld hl,(DirTotal)
    inc hl
    ld (DirTotal),hl
    ld a,h
    or a
    jr nz,.counted
    ld a,l
    ld (DirCount),a
.counted
    or a
    ret

; Valid index HL -> A bank, HL descriptor in window 3.
Descriptor
    add hl,hl
    add hl,hl
    ld a,h
    rlca
    rlca
    and 3
    add a,PAGE_DIR_INDEX
    set 7,h
    set 6,h
    ret

GetEntry
    ld l,a
    ld h,0
GetEntry16
    call Lookup
    ret c
    ld a,(Source)
    cp 2
    ret z
    ld a,(DirNamePageRead)
    SETPAGE3 a
    ld hl,(DirNameRead)
    ld de,EntryBuf
    ldi
    ; Flag may be zero. Only the name terminator ends the record.
.name
    ld a,(hl)
    ldi
    or a
    jr nz,.name
    RESTPAGE3
    ld hl,EntryBuf
    or a
    ret
DirNameRead dw 0
DirNamePageRead db 0

Type16
    call Kind16
    jr c,.none
    cp #ff
    jr z,.none
    or a
    ret
.none xor a
    ret
Kind16
    call Lookup
    ret c
    ld a,(Source)
    cp 2
    jr z,.native
    ld a,(DirKind)
    or a
    ret
.native
    ld a,(hl)
    or a
    ld a,#ff
    ret z
    call DetectFormat
    or a
    ret
Lookup
    ld a,(Source)
    cp 2
    jr nz,.sd
    ld a,h
    or a
    scf
    ret nz
    ld a,l
    jp NativeGetEntry
.sd
    ld de,(DirTotal)
    or a
    sbc hl,de
    ccf
    ret c
    add hl,de
    call Descriptor
    SETPAGE3 a
    ld e,(hl)
    inc hl
    ld d,(hl)
    inc hl
    ld (DirNameRead),de
    ld a,(hl)
    ld (DirNamePageRead),a
    inc hl
    ld a,(hl)
    ld (DirKind),a
    RESTPAGE3
    or a
    ret

; Stable partition in RAM. All folders pass every filter. Knowing their
; count lets us append both groups in one scan, with no name copies.
FilterKind db 0
Filtered dw 0
FolderSlot dw 0
MappedList db 0
Filter16
    ld (FilterKind),a
    call Count
    ld (Filtered),hl
    xor a
    ld (MappedList),a
    ld hl,(FolderCount)
    ld a,(FilterKind)
    or h
    or l
    ld hl,(Filtered)
    ret z
    call PlayerPump
    ld a,1
    ld (DirIO),a
    ld (MappedList),a
    ld hl,(FolderCount)
    ld (Filtered),hl
    ld hl,0
    ld (FolderSlot),hl
.loop
    push hl
    call Kind16
    pop de
    jr c,.done
    ld hl,FolderSlot
    cp #ff
    jr z,.take
    ld b,a
    ld a,(FilterKind)
    or a
    jr z,.file
    cp FILTER_ALL
    jr c,.exact
    ld a,b
    or a
    jr z,.skip
    cp FMT_LAST+1
    jr nc,.skip
    sub FMT_MOD
    cp FMT_S3M-FMT_MOD+1
    ld b,FILTER_DIGI
    jr c,.group
    ld b,FILTER_PSG
.group
    ld a,(FilterKind)
    cp FILTER_ALL
    jr z,.file
.exact
    cp b
    jr nz,.skip
.file
    ld hl,Filtered
.take
    ld c,(hl)
    inc hl
    ld b,(hl)
    inc bc
    ld (hl),b
    dec hl
    ld (hl),c
    dec bc
    ld h,b
    ld l,c
    call IndexPtr
    SETPAGE3 a
    ld (hl),e
    inc hl
    ld (hl),d
    RESTPAGE3
.skip
    ex de,hl
    inc hl
    jr .loop
.done
    xor a
    ld (DirIO),a
    ld hl,(Filtered)
    ret
Index16
    ld de,(Filtered)
    or a
    sbc hl,de
    ccf
    ret c
    add hl,de
    ld a,(MappedList)
    or a
    ret z
    call IndexPtr
    SETPAGE3 a
    ld e,(hl)
    inc hl
    ld d,(hl)
    RESTPAGE3
    ex de,hl
    or a
    ret
IndexPtr
    ld a,PAGE_DIR_FILTER
    bit 5,h
    jr z,.first
    inc a
.first
    add hl,hl
    set 7,h
    set 6,h
    ret

FolderCount dw 0
CountFolder
    ld hl,(FolderCount)
    inc hl
    ld (FolderCount),hl
    ret
