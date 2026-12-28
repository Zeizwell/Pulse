; Состояния обмена Pulse. Вход в Backend_Scope один раз за кадр.
ScopeIdle        equ 0
ScopeAwaitConfig equ 1
ScopeAwaitFrame  equ 2
ScopeUnavailable equ #fe
ScopeDisabled    equ #ff
ScopeTimeoutTicks equ 8

; Одна пара символьных строк на страницу. Вся полоса идёт прямо в шрифт.
ScopeStride      equ WaveBlockBytes
ScopeGlyphAt     equ ViewLutBase+FontFirst*GlyphBytes
ScopeGroups      equ ScopeStride/AYFX_FONT_GROUP
ScopeMinHalfPx   equ 3
ScopeShiftPx     equ 96
    assert ScopeGroups*AYFX_FONT_GROUP == ScopeStride
    assert ScopeGroups > 0 && ScopeGroups <= 255
    assert ScopeBands*ScopeStride <= AYFX_FONT_MAX
    assert TrackerBands*ScopeStride <= AYFX_FONT_MAX
