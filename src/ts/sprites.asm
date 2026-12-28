; Ядро владеет курсором в SFILE 84, ряд 6, колонки 60..63 страницы PAGE_SPRITE.
; Основной вид использует SFILE 0..18, ряды 0..7. См. src/view/sprites.inc.
; Палитры определены в src/themes, цвет 0 спрайта прозрачен.
SPR_PAL         equ 14              ; номер палитры (текст - 13)
SPR_PAL_B       equ SPR_PAL<<4      ; в байте "палитра | тайл ст." описателя SFILE

SPC_CLEAR       equ #0              ; прозрачный
SPC_BLACK       equ #1
SPC_DGREY       equ #2              ; тёмно-серый 8,8,8
SPC_DBLUE       equ #3              ; серо-голубой тёмный 8,8,16
SPC_GREY        equ #4              ; серый 16,16,16
SPC_LBLUE       equ #5              ; серо-голубой светлый 16,16,24
SPC_WHITE       equ #6              ; белый 24,24,24
SPC_GREEN       equ #7              ; зелёный (горит, играет)
SPC_LGREEN      equ #8              ; светло-зелёный (его свет)
SPC_DGREEN      equ #9              ; тёмно-зелёный (его тень)
SPC_AMBER       equ #A
SPC_RED         equ #B
SPC_CYAN        equ #C

;-------- Палитра спрайтов интерфейса - в CRAM (DMA). Раз при старте, прерывания ещё выкл
Spr_Pal_Set
        ld hl,Spr_Pal_Dma
        jp set_ports_int

        ALIGN 2                     ; цвет: [gggBBBBB] [0RRRRRGG]
Spr_Pal_Data
    ThemePointer
Spr_Pal_End
    ASSERT Spr_Pal_End-Spr_Pal_Data == 32
SPR_CRAM        equ SPR_PAL*16      ; первый цвет палитры в CRAM (слова)
Spr_Pal_Dma
        db high DMASADDRL, low Spr_Pal_Data, high DMASADDRH, high Spr_Pal_Data, high DMASADDRX, PAGE_CORE0
        db high DMADADDRL, (SPR_CRAM&127)*2, high DMADADDRH, SPR_CRAM>>7, high DMADADDRX, 0
        db high DMALEN, 16-1, high DMANUM, 0, high DMACTR, DMA_RAM_CRAM, #FF
