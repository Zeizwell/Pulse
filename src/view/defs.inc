; Константы основной страницы. Размеры экрана и списков в deck.asm.

; view/main
DMASTATUS equ #27af
RowColor equ 90           ; исходный атрибут строки вне видимых колонок

; view/widgets
TL_SCR_H equ #c0

; Геометрия спрайтов в пикселях. Мышь работает в ячейках 4x8.
LOGO_X equ 6
LOGO_Y equ 1
TR_X equ 80
TR_Y equ 76
TR_STEP equ 20
TR_COUNT equ 5
TR_PLAY equ 1
TR_PAUSE equ 2
TR_TILE equ 16
TR_PALETTE equ 11
TR_COL equ TR_X/4
TR_ROW equ TR_Y/8
TR_H equ ((TR_Y & 7)+16+7)/8
    assert TR_TILE >= 16             ; слева 16 тайлов логотипа
    assert TR_TILE+4*TR_COUNT <= 64
    assert TR_PALETTE+1 < 13         ; текст и курсор используют 13 и 14
    assert TR_X % 4 == 0 && TR_STEP % 4 == 0
    assert TR_X+TR_STEP*(TR_COUNT-1)+16 <= 256
PauseGlyph equ #de
PeakHold equ 10
BandInputSize equ 60+44
ClockThreshold equ 100*60*50
; В обычной сборке сразу открываем плеер. Диагностика только для отладки.
DebugInit equ 0

WaveSlot equ TR_COUNT+6
WavePitch equ 32
