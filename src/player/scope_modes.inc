; Формат, упаковка, W/H в знаках, каналов в ряду/всего, маска из
; детектора, пределы полуволны и сдвиг в пикселях (LE16).
ScopeModes
    db AYFX_FONT_1BPP,AYFX_FONT_CHAR8,WideStep,TrackerWaveH,3,3,0,ScopeMinHalfPx,WideStep*8
    dw ScopeShiftPx
    db AYFX_FONT_1BPP,AYFX_FONT_CHAR8,ChannelStep,TrackerWaveH,6,6,0,ScopeMinHalfPx,ChannelStep*8
    dw ScopeShiftPx
    db AYFX_FONT_1BPP,AYFX_FONT_CHAR8,WideStep,ScopeSingleH,3,3,0,ScopeMinHalfPx,WideStep*8
    dw ScopeShiftPx
    db AYFX_FONT_1BPP,AYFX_FONT_CHAR8,WideStep,ScopeDualH,3,6,0,ScopeMinHalfPx,WideStep*8
    dw ScopeShiftPx
    assert $-ScopeModes == 4*AYFX_FONT_CFG_N
