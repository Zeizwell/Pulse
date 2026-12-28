; Сохраняем CP866 и курсоры FT2. Служебные знаки находятся перед пробелом.
    org #c000
    incbin "assets/cp866bold.SpecCHR",0,GLYPH_PROGRESS*8
    db 0,0,0,#ff,#ff,0,0,0
    db 0,0,#7e,#7e,#7e,#7e,0,0
    db #18,#18,#18,#18,#18,#18,#18,#18
    db 0,0,0,0,0,0,0,0
    assert $ == #c000+32*8
    incbin "assets/cp866bold.SpecCHR",32*8,(#b0-32)*8
    ; Только диапазон рамок CP866. Буквы и служебные знаки FT2 сохраняются.
    include "src/ts/band_glyphs.inc"
    ; Узкие флаги 5x5, один пиксель на штрих. Основной алфавит не меняется.
    assert $ == #c000+GLYPH_TONE*8
    db 0,0,#7c,#10,#10,#10,#10,0
    db 0,0,#7c,#40,#78,#40,#7c,0
    db 0,0,#44,#64,#54,#4c,#44,0
    db 0,0,#7c,#40,#78,#40,#40,0
    incbin "assets/cp866bold.SpecCHR",(GLYPH_FX+1)*8
    assert $ == #c800
    savebin "build/font.bin",#c000,2048