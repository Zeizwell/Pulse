; Таблицы вида в окне 2. Как Note_T в FT2, но SDK нумерует ноты с нуля.
; L — исходный байт ячейки. INC H выбирает следующий знак. #FE — снятие.
    align 256
Note_T
    dup 8
    db "CCDDEFFGGAAB"
    edup
    ds 254-96,'.'
    db 'O','.'
    dup 8
    db "-#-#--#-#-#-"
    edup
    ds 254-96,'.'
    db 'F','.'
    dup 8,oct
    ds 12,'1'+oct
    edup
    ds 254-96,'.'
    db 'F','.'
    assert $-Note_T == 768
Hex_T
    dup 256,n
    db '0'+(n>>4)+(((n>>4)+6)>>4)*7
    edup
    dup 256,n
    db '0'+(n&15)+(((n&15)+6)>>4)*7
    edup
Sym_T
    db "0123456789ABCDEFGHIJKLMNOPQRSTUVW"
    ds 256-33,'.'
Vol_T
    dup 16,n
    ds 4,'0'+n+((n+6)>>4)*7
    edup
    db 'F'
    ds 191,'.'
    assert $-Note_T == 7*256

; 15 знаков уровня. Начало окна — 15 минус число включённых делений.
MeterAttr
    ds 15,InkMeterOn
    ds 15,InkMeterOff
    align 256
MeterNarrow
    dup 16,n
    db low MeterAttr+15-((n+1)/2)
    edup
    ds 240,low MeterAttr+15
MeterWide
    dup 16,n
    db low MeterAttr+15-n
    edup
    ds 240,low MeterAttr+15
    assert high MeterAttr == high (MeterAttr+29)

    include "src/view/band_tiles.inc"

    align 256
TickAdvance
    dup 256,n
    db low (PanelWidth*n)
    edup
    dup 256,n
    db high (PanelWidth*n)
    edup

    include "src/view/wave_lut.inc"
