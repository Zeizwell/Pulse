PAGE_CORE0  equ #00
PAGE_CORE1  equ #01
PAGE_CORE2  equ #02
PAGE_CORE3  equ #03
PAGE_VIEW   equ #04
PAGE_DRIVER equ #06
PAGE_MEANDR equ #07
PAGE_VIEW_LUT equ #1b   ; #05 занят резидентом загрузчика SPG
PAGE_MENU_BACK equ #1c
PAGE_SPECTRUM equ #1d   ; периоды AY, отдельно от шрифтов и музыки
PAGE_SPRITE equ #08
PAGE_GS_LOG equ #0e
PAGE_GS_LOG_FONT equ PAGE_GS_LOG ^ 1
PAGE_TEXT   equ #10
PAGE_FONT   equ #11
PAGE_TEXT_B equ #12
PAGE_FONT_B equ #13
    assert PAGE_FONT_B == (PAGE_TEXT_B ^ 1)
    assert (PAGE_TEXT ^ PAGE_TEXT_B) == 2
PAGE_FAT_CODE equ #14
PAGE_FAT_WORK equ #15
DiskNameSize equ 64
PAGE_PLAYER equ #19
PAGE_PT equ #1a
PAGE_FT1 equ #1e
PAGE_VTX equ #0d
PAGE_FXM equ #0c
PAGE_PSM equ #0b
PAGE_PSC equ #0a
PAGE_PT1 equ #09
PAGE_STP equ #16
PAGE_SQT equ #17
PAGE_ASC equ #18
PAGE_STC equ #1f
PAGE_PANELS equ #20
    assert (PAGE_PANELS & 7) == 0
PAGE_AY equ #21
PAGE_MUSIC equ #22
    assert PAGE_AY+2 < PAGE_END
PAGE_NOISE equ #B7
PAGE_END equ PAGE_NOISE
    assert PAGE_NOISE+9 == #C0
; Directory descriptors: four pages, 4096 x 4 bytes each. Names grow on demand.
PAGE_DIR_INDEX equ #58
PAGE_DIR_FILTER equ PAGE_DIR_INDEX+4
PAGE_DIR_NAMES equ PAGE_DIR_FILTER+2
DIR_NAME_PAGES equ 32          ; 512 KiB, packed variable-length names
PAGE_DIR_END equ PAGE_DIR_NAMES+DIR_NAME_PAGES
    assert PAGE_DIR_END <= PAGE_NOISE
STACK_TOP equ #4000
CACHE_WIN equ 3
    assert PAGE_FONT == (PAGE_TEXT ^ 1)
    assert PAGE_MUSIC+1 < PAGE_END
CACHECONF equ #2BAF

 ; 2 набора по 6 пар VPAGE и VPAGE XOR 1. За окном музыки.
PAGE_WAVE_A equ #40
PAGE_WAVE_B equ PAGE_WAVE_A+ScopeBands*WavePageStep
    assert PAGE_WAVE_B+ScopeBands*WavePageStep <= PAGE_DIR_INDEX
    assert PAGE_WAVE_A > PAGE_AY+2 && PAGE_WAVE_B+ScopeBands*WavePageStep-1 < PAGE_END
