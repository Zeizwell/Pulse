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
    db #1a,0,#1b,MenuTileY,#1c,PAGE_PANELS
    db #1d,128+MenuTileX,#1e,MenuTileY,#1f,PAGE_PANELS
    db #26,MenuTileBytes/2-1,#28,2,#27,#31,#ff
