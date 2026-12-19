; Приватная RAM страницы ядра. Обмен с плагинами идёт через SHARED.

; core/main
PendingPage db 0
BorderColor db ProfIdle
Reply ds 64
Request ds 5
Cur_Blink db 1

; core/api
RowOrder dw 0
TempoSpeed dw 0

; core/events
ByteCount db 0
ByteBuf ds 64,0

; core/row
RowSerial dw 0
EndCount dw 0

; pt_player — очередь IM1
PT3Ready db 0
PT3EndPending db 0
PT3Late dw 0
    align 64
PT3EventsNext ds 6*AyEventSize
RowFront ds RowSize
PT3CanInterrupt db 0
PT3Regs ds 30,0

; pt_player — строка
GroupOrder db 0
GroupPattern db 0
GroupSpeed db 0
GroupRow db 0
Tail dw 0
PT3Mask db 0

; pt_player — анализ длины
; Три записи по четыре байта. Указатель потока, счётчик строк до
; следующего события, интервал из команды #B1. Пропуск может перейти
; через границу паттерна. Отложенные эффекты разбирать с конца списка.
ScanVoices ds 12
ScanEffects ds 64
ScanIndex db 0
ScanSpeed db 0
ScanLast dw 0
ScanSP dw 0
ScanBudget dw 0
ScanTable dw 0
ScanSeen ds 256

; core/ay
ImagePage db 0
ImageStart dw 0
ImageSize dw 0
Sectors db 0

; core/files
EntryBuf ds 64,0
NewFormat db 0
ReadPage db 0
PagesLeft dw 0
BlockSize dw 0
LastBytes dw 0
StreamOpen db 0

; core/native
Selected db 0
ReplyLen db 0
IDs ds DirMax*2
PollFrame db 0
PollBudget db 0
AsyncLoad db 0
