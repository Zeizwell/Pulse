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

NoticeFrame
    ld de,TextBase+16*TextStride+2
    call .edge
    inc d
.middle
    ld e,2
    ld c,AttrPath
    ld a,GLYPH_RAIL_RIGHT
    call PutCh
    ld b,58
    call Spaces
    ld a,GLYPH_RAIL
    call PutCh
    inc d
    ld a,d
    cp high (TextBase+20*TextStride)
    jr c,.middle
    ld e,2
.edge
    ld b,60
    ld c,AttrPanel
    jp Spaces

DrawNotice
    ld a,(PlayState)
    cp PS_LOADING
    jp z,DrawLoading
    call NoticeFrame
    ld a,(Error)
    cp ERR_AY_FX+1
    jr c,.valid
    ld a,ERR_STATE
.valid
    cp ERR_DISK
    jr nz,.format
    ld a,(Source)
    cp 2
    jr nc,.generic
    ld a,(DiskStage)
    dec a
    cp 5
    jr nc,.generic
    add a,a
    ld e,a
    ld d,0
    ld hl,DiskMessages
    add hl,de
    call IndirectHL
    ld de,ErrorAt
    ld c,InkError
    call PutStr
    ld a,(DiskCode)
    call HexPair
    ret
.generic
    ld a,ERR_DISK
    jr .message
.format
    cp ERR_FORMAT
    jr nz,.message
    call FormatMessage
    ret
.message
    add a,a
    ld e,a
    ld d,0
    ld hl,Messages
    add hl,de
    call IndirectHL
    ld de,ErrorAt
    ld c,InkError
    call PutStr
    ld a,(Error)
    cp ERR_TIMEOUT
    ret nz
    ld a,(Format)
    cp FMT_MOD
    jr z,.command
    ld a,(GS_Kind)
    cp GS_CLASSIC
    ret nz
.command
    ld a,(GSTimeoutCmd)
    or a
    ret z
    ld a,' '
    call PutCh
    ld a,'#'
    call PutCh
    ld a,(GSTimeoutCmd)
    jp HexPair

LoadingAt equ TextBase+(LoadingY+1)*TextStride+LoadingX+1
LoadingBar equ LoadingAt+2*TextStride
DrawLoading
    ld d,high (TextBase+LoadingY*TextStride)
.row
    ld e,LoadingX
    ld bc,LoadingWidth*256+AttrPanel
    call Spaces
    inc d
    ld a,d
    cp high (TextBase+(LoadingY+LoadingHeight)*TextStride)
    jr c,.row
    ld de,LoadingAt
    ld hl,.title
    ld c,AttrPanel
    call PutStr
    ld hl,Pending
    ld bc,(LoadingInner-9)*256+PanelPaper+AttrTrackValue
.name
    ld a,(hl)
    or a
    jr z,.size
    call PutCh
    inc hl
    djnz .name
.size
    ld de,LoadingAt+TextStride
    ld hl,.label
    ld c,AttrPanel
    call PutStr
    ld c,PanelPaper+AttrTrackValue
    ld hl,(LoadPtr)
    ld a,h
    or l
    jr nz,.known
    ; Before Begin16 the shared length still belongs to the previous file.
    ld hl,.unknown
    call PutStr
    jr .meter
.known
    ld hl,(Length32+1)
    srl h
    rr l
    srl h
    rr l
    ld a,h
    or l
    jr nz,.kb
    ld hl,(Length32)
    call .decimal
    ld hl,.bytes
    jr .unit
.kb
    call .decimal
    ld hl,.kilobytes
.unit
    call PutStr
.meter
    ld de,LoadingBar
    ld bc,LoadingInner*256+PanelPaper+InkMeterOff
.bar
    ld a,GLYPH_PROGRESS
    call PutCh
    djnz .bar
    ld hl,(LoadPtr)
    ld a,h
    or l
    ret z
    ld de,(Length32)
    ld a,(Length32+2)
    or a
    jr z,.scale
    inc hl
    ld de,(Length32+1)
.scale
    ld a,d
    or e
    ret z
    ld c,(hl)
    inc hl
    ld b,(hl)
    ld hl,0
    ld ix,LoadingBar+128
    ld a,LoadingInner
.loop
    add hl,bc
    jr c,.carry
    sbc hl,de
    jr nc,.full
    add hl,de
    jr .next
.carry
    or a
    sbc hl,de
.full
    ld (ix),PanelPaper+InkMeterOn
    inc ix
.next
    dec a
    jr nz,.loop
    ret
.decimal
    ld ix,.digits
    ld b,5
.digit
    push bc
    ld c,(ix)
    ld b,(ix+1)
    ld a,'0'-1
.sub
    inc a
    add hl,bc
    jr c,.sub
    or a
    sbc hl,bc
    pop bc
    inc ix
    inc ix
    cp '0'
    jr nz,.write
    ld a,e
    cp low LoadingAt+9
    jr z,.skip
    ld a,'0'
.write
    call PutCh
.skip
    djnz .digit
    ret
.digits dw -10000,-1000,-100,-10,-1
.title db "Loading: ",0
.label db "Size:    ",0
.unknown db "...",0
.bytes db " B",0
.kilobytes db " KB",0
