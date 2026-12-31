; Общее ОЗУ ядра, отображается при любом плагине. Запись транспорта только через API.
SHARED equ #3000
PlayState equ SHARED
Format equ SHARED+1
Cards equ SHARED+2
Caps equ Cards
GS_Kind equ Cards+1
GS_LastPage equ Cards+2
GS_Ver equ Cards+3
Mounted equ Cards+6
AY_Profile equ Cards+7 ; #FF в битах 0..3, #FE в битах 4..7. См. sdk/pulse.inc
CardsEnd equ Cards+8
AY_FX_Ver equ SHARED+15 ; два байта INFO для #FF и #FE, 0 если нет ответа
AY_FX_Mask equ SHARED+17 ; бит 0 для #FF, бит 1 для #FE
Length32 equ SHARED+10
MasterValue equ SHARED+14
ActiveView equ SHARED+18
NextView equ SHARED+19
BackPage equ SHARED+20
DriveNo equ SHARED+21
Filter equ SHARED+22
Selection equ SHARED+23
Top equ SHARED+24
MasterPct equ SHARED+25
Source equ SHARED+26
DirCount equ SHARED+27
; Маска звучащих FX Trinity/SNDH. Биты 0..5 соответствуют A..C2.
; Плагин публикует при выводе тика, при остановке сбрасывает.
AyFxActive equ SHARED+28
Title equ SHARED+32 ; 63 байта
AyData equ SHARED+96
AyChips equ AyData
AyOrder equ AyData+1
AyPattern equ AyData+2
AyRow equ AyData+3
AySpeed equ AyData+4
AyLength equ AyData+5 ; число позиций
AyLoop equ AyData+6
AyFlags equ AyData+7 ; биты 0 позиция, 1 паттерн, 2 строка, 3 скорость, 4 длина, 5 цикл
AyTicks equ AyData+8 ; 32 бита, время в тиках
AyNotes equ AyData+12 ; шесть пар нота 0..95 (#ff нет ноты), громкость AY
AyRegs equ AyData+24 ; 2 x 14
AyDataSize equ 52
AyShapes equ AyData+AyDataSize ; последние записанные R13, по байту на AY
    assert AyShapes+2 <= SHARED+160
AyTitle equ SHARED+160 ; 64 байта, нуль в конце
AyModule equ SHARED+224
AySize equ SHARED+226
ViewDirty equ SHARED+228
; Снимок Pulse_Probe до загрузки трека. Значения #20/#21 в байтах LE24.
; Объём, объявленный интерфейсом GS, может отличаться от распаянной RAM.
GS_MemFlags equ SHARED+229 ; бит 0 достоверен #20, бит 1 достоверен #21
GS_Total    equ SHARED+230 ; #20 общая доступная память
GS_Free     equ SHARED+233 ; #21 свободно на момент опроса, возможно 0
GS_MemEnd   equ SHARED+236
ProfileEnabled equ SHARED+236 ; 0 — нет записи в BORDER, 1 — разметка кадра
; On ERR_FORMAT: identify where loading stopped, without loosening CHECK.
LoadStage equ SHARED+237
LoadProbe equ SHARED+238 ; length BE, first four bytes, bytes 100..104
LoadExt equ 1
LoadPTSize equ 2
LoadTSTag equ 3
LoadHeader equ 4
LoadOrders equ 5
LoadTable equ 6
LoadPointers equ 7
LoadInit equ 8
LoadFTC equ 9
LoadSTC equ 10
LoadASC equ 11
LoadSTP equ 12
LoadSQT equ 13
DiskStage equ SHARED+249 ; local SD only: 1 init, 2 mount, 3 directory, 4 find, 5 read
DiskCode equ SHARED+250 ; raw A from last FAT32 call
    assert LoadProbe+11 <= DiskStage
AYReadback equ SHARED+251 ; R0: FF 55/AA, FE AA/55, FF again (AA if independent)
    assert AYReadback+5 <= SHARED+256
AyEvents equ SHARED+256
AyEventSize equ 64
EventTick equ 0
EventCount equ 4 ; bit 7 = overflow
EventNote equ 5 ; #ff if no note
EventCodes equ 6 ; up to 19 codes
EventOffsets equ 25 ; 19 LE16 offsets from AyModule
GS_RomText equ AyEvents+6*AyEventSize ; ASCIIZ 1.05a, empty if unknown. Independent of Trinity GS_Ver.
GSLastCmd equ GS_RomText+6
GSTimeoutCmd equ GSLastCmd+1
SharedEnd equ GSTimeoutCmd+1
; Номера раскладок API Pulse_Fonts. Ноль отключает растровые подмены.
FontTracker3 equ 1
FontTracker6 equ 2
FontScope3 equ 3
FontScope6 equ 4
FontFirst equ #80
ScopeValid equ SHARED+#5ff
ScopeEnd equ ScopeValid+1
AyAuthor equ ScopeValid-33 ; 32 символа автора + нуль, вне снимков строк
GSLogVisible equ AyAuthor-1
VIEW_INIT equ #4000
VIEW_TICK equ #4003
VIEW_LEAVE equ #4006
VIEW_FILES equ 0
