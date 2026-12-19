; Из FT2. Показ в IM1, синхронизация второй страницы через DMA перед дорисовкой.
Scr_Show_Pg db PAGE_TEXT
Font2_Init
        SETPAGE2 PAGE_FONT
        SETPAGE3 PAGE_FONT_B
        ld hl,#8000
        ld de,#C000
        ld bc,256*8
        ldir
        RESTPAGE3
        RESTPAGE2
        ret
    ASSERT PAGE_FONT_B == (PAGE_TEXT_B ^ 1)

;-------- Страница Scr_Show_Pg (36 строк по 256) -> в другую (DMA, ждём конца)
Scr_Copy
        ld a,(Scr_Show_Pg)
        ld (Scr_Dma+5),a            ; источник - видимая
        xor PAGE_TEXT^PAGE_TEXT_B
        ld (Scr_Dma+11),a           ; приёмник - другая
        ld hl,Scr_Dma
        call set_ports
        jp dma_wait
Scr_Dma db high DMASADDRL,0, high DMASADDRH,0, high DMASADDRX,0
        db high DMADADDRL,0, high DMADADDRH,0, high DMADADDRX,0
        db high DMALEN,128-1, high DMANUM,36-1, high DMACTR,DMA_RAM|DMA_SALGN|DMA_DALGN, #FF
