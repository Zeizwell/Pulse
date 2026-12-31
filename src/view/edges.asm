; Три варианта контура SD/Filter хранятся в свободной половине строк
; карты T1. Только при открытии, смене или закрытии меню меняем три
; строки по 13 слов. Атрибуты и шрифт файлового окна не затрагиваем.
MenuTileY equ DriveY-1
MenuTileX equ FilePanelX
MenuTileBytes equ FilePanelW
    assert (MenuTileX | MenuTileBytes) % 2 == 0
    assert 3*MenuTileBytes <= 128
MenuEdges
    ld a,(MenuKind)
    ld l,a
    ld h,0
    ld de,MenuSources
    add hl,de
    ld a,(hl)
    ld (MenuEdgeDMA+1),a
    ld hl,MenuEdgeDMA
    jp set_ports
MenuSources db 0,MenuTileBytes,2*MenuTileBytes
MenuEdgeDMA
    db #1a,0,#1b,13,#1c,PAGE_PANELS
    db #1d,128+MenuTileX,#1e,MenuTileY,#1f,PAGE_PANELS
    db #26,MenuTileBytes/2-1,#28,2,#27,#31,#ff

; Copy the viewport template on a viewport transition.
DeckBevels
    ld a,DeckHitHeight
    ld (DeckField+3),a
    ld a,(Format)
    cp FMT_MOD
    ld a,0
    jr nz,.apply
    ld a,(DeckMode)
    or a
    jr z,.apply
    ld a,35-DeckY
    ld (DeckField+3),a
    ld a,PanelW
.apply
    ld hl,ModTop+1
    ld (hl),a
    ld a,#ff
    ld (FrameMode),a
    call dma_wait
    ld hl,ModTop
    call set_ports
    jp dma_wait
ModTop
    db #1a,0,#1b,17,#1c,PAGE_PANELS
    db #1d,128,#1e,17,#1f,PAGE_PANELS
    db #26,31,#28,18,#27,#31,#ff

; Shared T1 map. Select the parameter recesses only on header refresh.
HeaderTileY equ (ParamsAt-TextBase)/TextStride-1
HeaderTileRows equ DeckY-HeaderTileY
    assert HeaderTileY+HeaderTileRows == 13 && PanelW*2 <= 128
HeaderTiles
    db #1a,0,#1b,HeaderTileY,#1c,PAGE_PANELS
    db #1d,128,#1e,HeaderTileY,#1f,PAGE_PANELS
    db #26,PanelW/2-1,#28,HeaderTileRows-1,#27,#31,#ff