; Константы основной страницы. Размеры экрана и списков в deck.asm.

; view/main
RowColor equ TextCols           ; исходный атрибут строки вне видимых колонок

; view/widgets
TL_SCR_H equ high TextBase

; Геометрия спрайтов в пикселях. Мышь работает в ячейках 4x8.
SpriteStride equ 256
LogoHeight equ 24
LogoWidth equ 128
LogoRowBytes equ LogoWidth/2
LogoWordX equ 22        ; first pixel of P in source
LogoWordBytes equ LogoRowBytes-LogoWordX/2
LogoPadLeft equ 1
LogoPadRight equ LogoRowBytes-LogoWordBytes-LogoPadLeft
TR_X equ 108
TR_Y equ 16
TR_STEP equ 16
TR_COUNT equ 6
TR_PLAY equ 1
TR_PAUSE equ 2
TR_TILE equ 16
TR_COL equ TR_X/4
TR_ROW equ TR_Y/8
TR_H equ ((TR_Y & 7)+16+7)/8
    assert TR_TILE >= 16             ; слева 16 тайлов логотипа
    assert TR_TILE+4*TR_COUNT <= 64
    assert TR_PALETTE == 13 && TR_PALETTE == LOGO_PALETTE
    assert TR_X % 4 == 0 && TR_STEP % 4 == 0
    assert TR_X+TR_STEP*(TR_COUNT-1)+16 <= 256
PauseGlyph equ #de
BandInputSize equ WaveColumns+4
; В обычной сборке сразу открываем плеер. Диагностика только для отладки.
DebugInit equ 0
    include "src/view/loading.inc"
