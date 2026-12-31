; T1: карта и графика на одной странице. Палитра общая с кнопками.
; При смене меню MenuEdges обновляет только контуры двух кнопок.
PanelOpen
    call MenuEdges
    ld hl,PanelRegisters
    jp set_ports
PanelRegisters
    db high TMPAGE,PAGE_PANELS,high T1GPAGE,PAGE_PANELS
    db high T1XOFFSL,0,high T1XOFFSH,0,high T1YOFFSL,0,high T1YOFFSH,0
    db high PALSEL,TR_PALETTE|((TR_PALETTE>>2)<<PAL_T1PAL_BS)
    db high TSCONFIG,TSU_SEN|TSU_T1EN,#ff
PanelClose
    ld bc,TSCONFIG
    ld a,TSU_SEN
    out (c),a
    ret
