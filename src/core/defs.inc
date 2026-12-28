; Внутренние константы резидента. Публичные смещения только в sdk/pulse.inc.

; core/files
DirTemp equ #fe00
DirMax equ (DirTemp-#c000)/64

; Линейная копия внутри банка ядра. Только при DI, в том числе из IM1.
; TS-Conf передаёт целые слова, DMALEN = число слов минус один.
; Перед настройкой ждём предыдущий DMA, перед возвратом — наш.
; Портит AF, BC. Окна памяти и режим прерываний не меняет.
    macro CoreCopyWords src,dst,nbytes
    assert ((src | dst | (nbytes)) & 1) == 0
    assert (nbytes) >= 2 && (nbytes) <= 512
    assert src+(nbytes) <= ViewBase && dst+(nbytes) <= ViewBase
    assert src+(nbytes) <= dst || dst+(nbytes) <= src
    call dma_wait
    ld bc,DMASADDRL
    ld a,low src
    out (c),a
    inc b
    ld a,high src
    out (c),a
    inc b
    ld a,PAGE_CORE0
    out (c),a
    inc b
    ld a,low dst
    out (c),a
    inc b
    ld a,high dst
    out (c),a
    inc b
    ld a,PAGE_CORE0
    out (c),a
    ld b,high DMALEN
    ld a,low ((nbytes)/2-1)
    out (c),a
    ld b,high DMANUM
    xor a
    out (c),a
    ld b,high DMACTR
    ld a,DMA_RAM
    out (c),a
    call dma_wait
    endm
