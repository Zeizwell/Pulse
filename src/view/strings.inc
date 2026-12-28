; Строки и таблицы основной страницы. Порядок States и Messages задан SDK.
Logo db "P U L S E",0
Trinity db "Trinity GS",0
Classic db "GS compatible",0
Blank db 0
PSGNames dw PSGUnknown,PSGAY,PSGYM,PSGFM,PSGFX
PSGUnknown db "?",0
PSGAY db "~8910",0
PSGYM db "~2149",0
PSGFM db "~2203",0
PSGFX db "FX",0
Silent db "No audio",0
TSOnly db "TS ",0
AyOnly db "AY ",0
Drive0 db "   SD 1  ",0
Drive1 db "   SD 2  ",0
Drive2 db " Trin SD ",0
Filters db "All",0,"PT3",0,"MOD",0,"XM ",0,"S3M",0,"PT2",0,"FTC",0,"STC",0,"ASC",0,"STP",0,"SQT",0,"AS0",0,"PT1",0,"PSC",0,"PSM",0,"FXM",0,"VTX",0,"YM ",0,"PSG",0,"SND",0

Up db "[..]",0
States dw Empty,Ready,Playing,Paused,Loading
Loading db "Loading... Esc cancels",0
Empty db "Stopped    Select a track",0
Ready db "Ready",0
Playing db "Now playing",0
Paused db "Paused",0
Messages dw Empty,BadState,DiskFail,BadFile,TooBig,NoGS,Timeout,Busy,Full,NeedTS,NeedFX
BadState db "Load a track first",0
DiskFail db "Check SD card / FAT32",0
DiskMessages dw DiskInitMsg,DiskMountMsg,DiskDirMsg,DiskFindMsg,DiskReadMsg
DiskInitMsg db "SD init $",0
DiskMountMsg db "FAT32 mount $",0
DiskDirMsg db "Directory $",0
DiskFindMsg db "Find file $",0
DiskReadMsg db "Read file $",0
BadFile db "Player rejected format",0
TooBig db "File size out of range",0
NeedFX db "AY FX required on selected chip",0
NeedTS db "TurboSound required - second AY not detected",0
NoGS db "No compatible card for this format",0
Timeout db "GS timeout",0
Busy db "Wait for current load",0
Full db "Directory cache full - partial list",0
TimeLabel db "Time: ",0
IdleClock db "--:--/--:--",0
IdleOrder db "--/--",0
IdleHex db "--",0
UnknownTime db "--:--",0
SongLabel db "Song: ",0
InfoLabel db "Info: ",0
OrderLabel db "Order: ",0
PatternLabel db "Pattern: ",0
SpeedLabel db "Speed: ",0
DiagHeading db "Hardware test",0
DiagLabels
    db high DiagGSAt,"General Sound",0
    db high DiagTotalAt,"Total RAM",0
    db high DiagFreeAt,"Free RAM",0
    db high DiagPageAt,"Page reply #23",0
    db high DiagApiAt,"Trinity API / firmware",0
    db high DiagSDAt,"Trinity SD service",0
    db high DiagPlayerAt,"Trinity player API",0
    db high DiagConfigAt,"AY configuration",0
    db high DiagFirstAt,"#FF   A1 B1 C1",0
    db high DiagSecondAt,"#FE   A2 B2 C2",0
    db 0
DiagSingle db "1 PSG   / 3 channels",0
DiagDual db "TurboSound / 6 channels",0
DiagNote db "~ estimated chip type       FX = Trinity AY response",0
DiagKeys db "R  Rescan                   Enter  Open player",0
DiagVersion db "FX API ",0
DiagYes db "yes",0
DiagNo db "-",0
DiagUnit db " KB",0
DriveItems dw .sd1,.sd2,.trinity
.sd1 db "SD 1",0
.sd2 db "SD 2",0
.trinity db "Trinity SD",0

PathSD1 db "SD1:/",0
PathSD2 db "SD2:/",0
PathTrinity db "Trin:/",0
PathNames dw PathSD1,PathSD2,PathTrinity
GsCaption db "GS:   ",0
ChipCaption db "Chip: ",0
NoGsLabel db "-",0
ClassicName db "Compatible",0
TrinityName db "Trinity",0
ChipDual db "TS",0
ChipSingle db "AY",0
ChipAbsent db "-",0
RamLabel db "RAM:  ",0
FXNames dw FXNone,FXOne,FXTwo,FXBoth
FXNone db 0
FXOne db "+FX1",0
FXTwo db "+FX2",0
FXBoth db "+FX",0
GSRowLabel db "Row: ",0
GSBpmLabel db "BPM: ",0

; Decimal вызывается также из каталога и диагностики, где окно 2 занято.
    align 256
DecTens
    dup 256,n
    db '0'+(n/10)
    edup
DecUnits
    dup 256,n
    db '0'+(n%10)
    edup
