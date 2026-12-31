DriverActive db 0
DriverChannels db 0
DriverLast db 0
DriverDirty db 0
DriverToggle
    ld a,(DriverActive)
    or a
    jr nz,DriverClose
    ld a,(Caps)
    and CAP_TRIN_GS
    ret z
    ld a,1
    ld (DriverActive),a
    ld a,8
    ld (DeckField+1),a
    ld a,27
    ld (DeckField+3),a
    SETPAGE2 PAGE_DRIVER
    call Drv.Open
    RESTPAGE2
    jr DriverRefresh
DriverClick
    SETPAGE2 PAGE_DRIVER
    call Drv.Click
    RESTPAGE2
    ld a,(DriverActive)
    or a
    jr z,DriverClose
    xor a
    ret
DriverClose
    xor a
    ld (DriverActive),a
    ld a,DeckY
    ld (DeckField+1),a
    ld a,DeckHitHeight
    ld (DeckField+3),a
    ld a,64
    call DriverTiles
DriverRefresh
    call TrackRedraw
    xor a
    ret
DriverTiles
    ld (.dma+1),a
    call dma_wait
    ld hl,.dma
    call set_ports
    jp dma_wait
.dma
    db #1a,0,#1b,#20,#1c,PAGE_DRIVER
    db #1d,128,#1e,7,#1f,PAGE_PANELS
    db #26,31,#28,28,#27,#31,#ff
