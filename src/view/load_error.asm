; Failure details live in the view LUT page. Keep the normal path untouched.
FormatMessage
    ld a,(LoadStage)
    cp LoadSQT+1
    jr c,.valid
    xor a
.valid
    push af
    add a,a
    ld e,a
    ld d,0
    ld hl,FormatReasons
    add hl,de
    call IndirectHL
    ld de,ErrorAt
    ld c,InkError
    call PutStr
    pop af
    cp LoadPTSize
    ret c
    ld hl,ProbeSize
    call PutStr
    ld hl,LoadProbe
    ld b,2
    call .hex
    ld a,' '
    call PutCh
    ld b,4
    call .hex
    ld a,' '
    call PutCh
    ld b,5
.hex
    ld a,(hl)
    inc hl
    push hl
    call HexPair
    pop hl
    djnz .hex
    ret
FormatReasons
    dw BadFile,UnknownExt,ShortPT,TsTagFail,HeaderFail
    dw OrdersFail,TableFail,PointerFail,InitFail,FTFail,STFail,ASCFail,STPFail,SQTFail
UnknownExt db "Unsupported file extension",0
ShortPT db "PT size / PT2 header",0
TsTagFail db "02TS footer",0
HeaderFail db "PT3 header",0
OrdersFail db "PT3 order list",0
TableFail db "PT3 pattern table",0
PointerFail db "PT3 channel pointer",0
InitFail db "AY init",0
FTFail db "FTC module",0
STPFail db "STP module",0
SQTFail db "SQT module",0
ASCFail db "ASC module",0
STFail db "STC module",0
ProbeSize db "  Size $",0
