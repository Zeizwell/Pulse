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

; Готовые строки атрибутов. Границы зон фиксированы для обеих шкал.
    macro MeterColors width,warning
    dup 16,v
    dup width,k
    if k >= v
    db InkMeterOff
    elseif k == width-1
    db InkMeterPeak
    elseif k >= warning
    db InkMeterHigh
    else
    db InkMeterOn
    endif
    edup
    edup
    endm
MeterLongColors
    MeterColors WideMeterW,11
    align 256
MeterNarrow
    dup 16,n
    db low MeterShortColors+((n+1)/2)*NarrowMeterW
    edup
    ds 16,low MeterShortColors
MeterShortColors
    MeterColors NarrowMeterW,6
    align 256
MeterWide
    dup 16,n
    db n*WideMeterW
    edup
    ds 240,0
    assert low MeterLongColors == 0 && high MeterShortColors == high MeterLongColors+1
    assert high MeterWide == high MeterNarrow+1

    include "src/view/band_tiles.inc"

    align 256
TickAdvance
    dup 256,n
    db low (ProgressWidth*n)
    edup
    dup 256,n
    db high (ProgressWidth*n)
    edup

    include "src/view/wave_lut.inc"

; R7 -> ключ канала. Бит 6 = тон выключен, бит 5 = шум выключен.
; Младшие 5 бит ключа содержат R8/R9/R10.
    align 256
MeterMixer
    dup 3,voice
    dup 256,mixer
    db (((mixer>>voice)&1)<<6) | (((mixer>>(voice+3))&1)<<5)
    edup
    edup
MeterTone
    dup 256,key
    db InkFlagOn+((key>>6)&1)*(InkFlagOff-InkFlagOn)
    edup
MeterEnvelope
    dup 256,key
    db InkFlagOff+((key>>4)&1)*(InkFlagOn-InkFlagOff)
    edup
MeterNoise
    dup 256,key
    db InkFlagOn+((key>>5)&1)*(InkFlagOff-InkFlagOn)
    edup
