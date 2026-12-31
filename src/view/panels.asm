    device ZXSPECTRUM128
    include "src/themes/active.inc"
    include "src/view/loading.inc"
; T1: 8x8 pixels, high nibble first. 0 exposes the text plane.
Clear equ 0
Shade equ PanelShadow & 15
Gap equ PanelGapInk & 15
Face equ ChannelDivider & 15
Light equ PanelLight & 15
ClearPair equ Clear*17
ShadePair equ Shade*17
GapPair equ Gap*17
FacePair equ Face*17
LightPair equ Light*17
ClearShade equ Clear*16+Shade
ClearGap equ Clear*16+Gap
ClearLight equ Clear*16+Light
ShadeClear equ Shade*16+Clear
ShadeGap equ Shade*16+Gap
GapShade equ Gap*16+Shade
GapLight equ Gap*16+Light
FaceClear equ Face*16+Clear
FaceShade equ Face*16+Shade
LightClear equ Light*16+Clear
LightGap equ Light*16+Gap
LightFace equ Light*16+Face

    macro TileLine count, a0, a1, a2, a3
    dup count
    defs 1,a0
    defs 1,a1
    defs 1,a2
    defs 1,a3
    edup
    endm

; Assemble 32 contiguous bytes, then scatter rows at the hardware stride.
    macro StartTile name
name equ #1000+tileIndex ; D: low pair 01
    org #8000
    endm
    macro EndTile
    assert $ == #8020 && tileIndex < 512
scan = 0
    dup 8
    org #4000+(tileIndex/64)*2048+(tileIndex%64)*4+scan*256
    dw {#8000+scan*4},{#8002+scan*4}
scan = scan+1
    edup
tileIndex = tileIndex+1
    endm

    org #4000
    defs #4000,0
tileIndex = 320

; Left/Right = vertical edges, Top/Bottom = horizontal edges.
; Double = shared divider, Join = crossing, Inset = recessed field.
; Each symbol is the complete T1 map word. Zero leaves the text visible.
    StartTile CornerTL
    defs 20, GapPair
    defs 4, LightPair
    TileLine 2, LightClear, ClearPair, ClearPair, ClearPair
    EndTile

    StartTile TopH
    defs 20, GapPair
    defs 4, LightPair
    defs 8, ClearPair
    EndTile

    StartTile CornerTR
    defs 20, GapPair
    TileLine 1, LightPair, LightPair, LightPair, LightGap
    TileLine 2, ClearPair, ClearPair, ClearPair, ShadeGap
    EndTile

    StartTile DoubleVTop
    defs 20, GapPair
    TileLine 1, GapLight, LightPair, LightPair, LightPair
    TileLine 2, GapLight, FaceClear, ClearPair, ClearPair
    EndTile

    StartTile RightTop
    defs 20, GapPair
    defs 4, LightPair
    TileLine 2, ClearPair, ClearPair, ClearPair, ClearShade
    EndTile

    StartTile LeftV
    TileLine 8, LightClear, ClearPair, ClearPair, ClearPair
    EndTile

    StartTile InsetTL
    defs 4, ClearPair
    TileLine 1, ClearPair, ClearPair, ShadePair, ShadePair
    TileLine 4, ClearPair, ClearPair, ShadeClear, ClearPair
    TileLine 1, ClearPair, ClearPair, LightPair, LightPair
    defs 4, ClearPair
    EndTile

    StartTile InsetTopH
    defs 4, ClearPair
    defs 4, ShadePair
    defs 16, ClearPair
    defs 4, LightPair
    defs 4, ClearPair
    EndTile

    StartTile InsetTRAtGap
    TileLine 1, ClearPair, ClearPair, ClearPair, ShadeGap
    TileLine 1, ShadePair, ShadePair, ShadeClear, ShadeGap
    TileLine 4, ClearPair, ClearPair, LightClear, ShadeGap
    TileLine 1, LightPair, LightPair, LightClear, ShadeGap
    TileLine 1, ClearPair, ClearPair, ClearPair, ShadeGap
    EndTile

    StartTile DoubleV
    TileLine 8, GapLight, FaceClear, ClearPair, ClearPair
    EndTile

    StartTile RightV
    TileLine 8, ClearPair, ClearPair, ClearPair, ClearShade
    EndTile

    StartTile RightVStart
    defs 28, ClearPair
    TileLine 1, ClearPair, ClearPair, ClearPair, ClearShade
    EndTile

    StartTile ShadeH
    defs 28, ClearPair
    defs 4, ShadePair
    EndTile

    StartTile ShadeEndAtGap
    TileLine 7, ClearPair, ClearPair, ClearPair, ShadeGap
    TileLine 1, ShadePair, ShadePair, ShadeClear, ShadeGap
    EndTile

    StartTile InsetRightAtGap
    TileLine 8, ClearPair, ClearPair, LightClear, ShadeGap
    EndTile

    StartTile DoubleHLeft
    TileLine 2, LightClear, ClearPair, ClearPair, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    TileLine 2, LightClear, ClearPair, ClearPair, ClearPair
    EndTile

    ; Shared 2/1/2/1/2 join. Only the first scanline closes a recessed field.
    macro PanelJoin name, p0, p1, p2, p3
    StartTile name
    TileLine 1, p0, p1, p2, p3
    defs 4, FacePair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 8, FacePair
    EndTile
    endm
    PanelJoin DoubleH, FacePair, FacePair, FacePair, FacePair
    PanelJoin JoinBeforeValue, FacePair, FacePair, FacePair, Face*16+Light
    PanelJoin JoinAfterValue, LightFace, FacePair, FacePair, FacePair

    StartTile JoinToTL
    defs 8, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, ClearPair
    TileLine 1, ClearPair, ClearShade, ShadePair, ShadePair
    EndTile

    StartTile JoinToTop
    defs 8, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, ClearPair
    defs 4, ShadePair
    EndTile

    StartTile JoinFromRightToTop
    TileLine 1, ClearPair, ClearPair, ClearPair, ClearLight
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, ClearPair
    defs 4, ShadePair
    EndTile

    StartTile JoinBottomToTop
    defs 4, LightPair
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, ClearPair
    defs 4, ShadePair
    EndTile

    StartTile JoinBottomToTR
    defs 4, LightPair
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, ClearPair
    TileLine 1, ShadePair, ShadePair, ShadeClear, ClearPair
    EndTile

    StartTile JoinInsetAtGap
    TileLine 1, LightPair, LightPair, LightClear, ShadeGap
    TileLine 1, ClearPair, ClearPair, ClearPair, ShadeGap
    TileLine 1, ShadePair, ShadePair, ShadePair, ShadeGap
    defs 8, GapPair
    TileLine 1, LightPair, LightPair, LightPair, LightGap
    TileLine 2, ClearPair, ClearPair, ClearPair, ShadeGap
    EndTile

    StartTile JoinAtDoubleV
    TileLine 2, GapLight, FaceClear, ClearPair, ClearPair
    TileLine 1, GapShade, ShadePair, ShadePair, ShadePair
    defs 8, GapPair
    TileLine 1, GapLight, LightPair, LightPair, LightPair
    TileLine 1, GapLight, FaceClear, ClearPair, ClearPair
    TileLine 1, GapLight, FaceClear, ShadePair, ShadePair
    EndTile

    StartTile JoinAtRightV
    TileLine 2, ClearPair, ClearPair, ClearPair, ClearShade
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    TileLine 1, ClearPair, ClearPair, ClearPair, ClearShade
    TileLine 1, ShadePair, ShadePair, ClearPair, ClearShade
    EndTile

    StartTile InsetLeftV
    TileLine 8, ClearPair, ClearShade, ClearPair, ClearPair
    EndTile

    StartTile InsetRightV
    TileLine 8, ClearPair, ClearPair, LightClear, ClearPair
    EndTile

    StartTile RightVGap
    TileLine 8, ClearPair, ClearPair, ClearPair, ShadeGap
    EndTile

    StartTile DoubleVShade
    TileLine 8, GapLight, FaceClear, ShadeClear, ClearPair
    EndTile

    StartTile RightVLight
    TileLine 8, ClearPair, ClearLight, ClearPair, ClearShade
    EndTile

    StartTile DoubleVLightBoth
    TileLine 1, GapLight, FaceClear, LightPair, LightPair
    TileLine 6, GapLight, FaceClear, ClearPair, ClearPair
    TileLine 1, GapLight, FaceClear, LightPair, LightPair
    EndTile

    StartTile LightBothH
    defs 4, LightPair
    defs 24, ClearPair
    defs 4, LightPair
    EndTile

    StartTile LightToHalfH
    defs 4, LightPair
    defs 24, ClearPair
    TileLine 1, ClearPair, ClearPair, LightPair, LightPair
    EndTile

    StartTile RightVLightBoth
    TileLine 1, LightPair, LightPair, ClearPair, ClearShade
    TileLine 6, ClearPair, ClearPair, ClearPair, ClearShade
    TileLine 1, LightPair, LightPair, ClearPair, ClearShade
    EndTile

    StartTile DoubleVLightShade
    TileLine 1, GapLight, FaceClear, LightPair, LightPair
    TileLine 6, GapLight, FaceClear, ClearPair, ClearPair
    TileLine 1, GapLight, FaceClear, ShadePair, ShadePair
    EndTile

    StartTile LightShadeH
    defs 4, LightPair
    defs 24, ClearPair
    defs 4, ShadePair
    EndTile

    StartTile LightToHalfShade
    defs 4, LightPair
    defs 24, ClearPair
    TileLine 1, ClearPair, ClearPair, ShadePair, ShadePair
    EndTile

    StartTile RightVLightShade
    TileLine 1, LightPair, LightPair, ClearPair, ClearShade
    TileLine 6, ClearPair, ClearPair, ClearPair, ClearShade
    TileLine 1, ShadePair, ShadePair, ClearPair, ClearShade
    EndTile

    StartTile DoubleVLightLeft
    TileLine 8, GapLight, FaceClear, LightClear, ClearPair
    EndTile

    StartTile RightVShadeLeft
    TileLine 8, ClearPair, ClearShade, ClearPair, ClearShade
    EndTile

    StartTile LightRightEdge
    TileLine 8, ClearPair, ClearPair, ClearPair, ClearLight
    EndTile

    StartTile ShadeCenterV
    TileLine 8, ClearPair, ClearPair, ShadeClear, ClearPair
    EndTile

    StartTile JoinFromBL
    TileLine 1, ClearPair, ClearLight, LightPair, LightPair
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 8, ClearPair
    EndTile

    StartTile JoinBottomToRight
    defs 4, LightPair
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, ClearPair
    TileLine 1, ClearPair, ClearPair, ClearPair, ClearShade
    EndTile

    PanelJoin JoinFromBottom, LightPair, LightPair, LightPair, LightPair

    StartTile JoinFromBR
    TileLine 1, LightPair, LightPair, LightClear, ClearPair
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 8, ClearPair
    EndTile

    StartTile DoubleHRight
    TileLine 2, ClearPair, ClearPair, ClearPair, ShadeGap
    TileLine 1, ShadePair, ShadePair, ShadePair, ShadeGap
    defs 8, GapPair
    TileLine 1, LightPair, LightPair, LightPair, LightGap
    TileLine 2, ClearPair, ClearPair, ClearPair, ShadeGap
    EndTile

    StartTile JoinShadeDoubleV
    TileLine 1, GapLight, FaceClear, ShadePair, ShadePair
    TileLine 1, GapLight, FaceClear, ClearPair, ClearPair
    TileLine 1, GapShade, ShadePair, ShadePair, ShadePair
    defs 8, GapPair
    TileLine 1, GapLight, LightPair, LightPair, LightPair
    TileLine 1, GapLight, FacePair, FacePair, FacePair
    TileLine 1, GapLight, FaceShade, ShadePair, ShadePair
    EndTile

    StartTile JoinShadeH
    defs 4, ShadePair
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, FacePair
    defs 4, ShadePair
    EndTile

    StartTile JoinHalfShade
    TileLine 1, ClearPair, ClearPair, ShadePair, ShadePair
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, FacePair
    defs 4, ShadePair
    EndTile

    StartTile JoinShadeRightV
    TileLine 1, ShadePair, ShadePair, ClearPair, ClearShade
    TileLine 1, ClearPair, ClearPair, ClearPair, ClearShade
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    TileLine 1, FacePair, FacePair, FacePair, FaceShade
    TileLine 1, ShadePair, ShadePair, ShadeClear, ClearShade
    EndTile

    StartTile JoinLightDoubleV
    TileLine 1, GapLight, FaceClear, LightPair, LightPair
    TileLine 1, GapLight, FaceClear, ClearPair, ClearPair
    TileLine 1, GapShade, ShadePair, ShadePair, ShadePair
    defs 8, GapPair
    TileLine 1, GapLight, LightPair, LightPair, LightPair
    TileLine 1, GapLight, FacePair, FacePair, FacePair
    TileLine 1, GapLight, FaceShade, ShadePair, ShadePair
    EndTile

    StartTile JoinLightH
    defs 4, LightPair
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, FacePair
    defs 4, ShadePair
    EndTile

    StartTile JoinHalfLight
    TileLine 1, ClearPair, ClearPair, LightPair, LightPair
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, FacePair
    defs 4, ShadePair
    EndTile

    StartTile JoinLightRightV
    TileLine 1, LightPair, LightPair, ClearPair, ClearShade
    TileLine 1, ClearPair, ClearPair, ClearPair, ClearShade
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    TileLine 1, FacePair, FacePair, FacePair, FaceShade
    TileLine 1, ShadePair, ShadePair, ShadeClear, ClearShade
    EndTile

    StartTile LightTL
    defs 4, LightPair
    TileLine 7, LightClear, ClearPair, ClearPair, ClearPair
    EndTile

    StartTile LightEndH
    TileLine 1, LightPair, LightPair, LightClear, ClearPair
    defs 28, ClearPair
    EndTile

    StartTile ShadeStartH
    defs 28, ClearPair
    TileLine 1, ClearPair, ClearShade, ShadePair, ShadePair
    EndTile

    StartTile ShadeEndH
    defs 28, ClearPair
    TileLine 1, ShadePair, ShadePair, ShadeClear, ClearPair
    EndTile

    StartTile DoubleVInsetLeft
    TileLine 8, GapLight, FaceShade, ClearPair, ClearPair
    EndTile

    StartTile RightVInsetRight
    TileLine 8, ClearPair, ClearPair, LightClear, ClearShade
    EndTile

    StartTile ShadeBL
    TileLine 7, LightClear, ClearPair, ClearPair, ClearPair
    defs 4, ShadePair
    EndTile

    StartTile ShadeFromRight
    TileLine 1, ClearPair, ClearPair, ClearPair, ClearLight
    defs 24, ClearPair
    defs 4, ShadePair
    EndTile

    StartTile ShadeFromLeft
    TileLine 1, LightClear, ClearPair, ClearPair, ClearPair
    defs 24, ClearPair
    defs 4, ShadePair
    EndTile

    StartTile ShadeBRGap
    TileLine 7, ClearPair, ClearPair, ClearPair, ShadeGap
    TileLine 1, ShadePair, ShadePair, ShadePair, ShadeGap
    EndTile

    StartTile LightStartH
    TileLine 1, ClearPair, ClearLight, LightPair, LightPair
    defs 28, ClearPair
    EndTile

    StartTile LightTopH
    defs 4, LightPair
    defs 28, ClearPair
    EndTile

    StartTile LightBottomH
    defs 28, ClearPair
    defs 4, LightPair
    EndTile

    StartTile LightBRGap
    TileLine 7, ClearPair, ClearPair, ClearPair, ClearGap
    TileLine 1, LightPair, LightPair, LightPair, LightGap
    EndTile

    StartTile LeftVInsetTL
    TileLine 7, LightClear, ClearPair, ClearPair, ClearPair
    TileLine 1, LightClear, ClearShade, ShadePair, ShadePair
    EndTile

    StartTile LeftVInsetLeft
    TileLine 8, LightClear, ClearShade, ClearPair, ClearPair
    EndTile

    StartTile DoubleHInsetLeft
    TileLine 1, LightClear, ClearLight, LightPair, LightPair
    TileLine 1, LightFace, FacePair, FacePair, FacePair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    TileLine 1, LightFace, FacePair, FacePair, FacePair
    TileLine 1, LightClear, ClearShade, ShadePair, ShadePair
    EndTile

    StartTile DoubleHInset
    defs 4, LightPair
    defs 4, FacePair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, FacePair
    defs 4, ShadePair
    EndTile

    StartTile DoubleHInsetRight
    TileLine 1, LightPair, LightPair, LightClear, ShadeGap
    TileLine 1, FacePair, FacePair, FacePair, ShadeGap
    TileLine 1, ShadePair, ShadePair, ShadePair, ShadeGap
    defs 8, GapPair
    TileLine 1, LightPair, LightPair, LightPair, LightGap
    TileLine 1, FacePair, FacePair, FacePair, ShadeGap
    TileLine 1, ShadePair, ShadePair, ShadeClear, ShadeGap
    EndTile

    StartTile LeftVInsetFill
    TileLine 7, LightClear, ClearShade, ClearPair, ClearPair
    TileLine 1, LightClear, ClearShade, FacePair, FacePair
    EndTile

    StartTile FillBottom
    defs 28, ClearPair
    defs 4, FacePair
    EndTile

    StartTile RightVInsetFill
    TileLine 7, ClearPair, ClearPair, LightClear, ShadeGap
    TileLine 1, FacePair, FacePair, LightClear, ShadeGap
    EndTile

    StartTile DoubleVJoinBottom
    TileLine 1, GapLight, LightPair, LightPair, LightPair
    TileLine 1, GapLight, FacePair, FacePair, FacePair
    TileLine 1, GapShade, ShadePair, ShadePair, ShadePair
    defs 8, GapPair
    TileLine 1, GapLight, LightPair, LightPair, LightPair
    TileLine 2, GapLight, FaceClear, ClearPair, ClearPair
    EndTile

    StartTile JoinBottomH
    defs 4, LightPair
    defs 4, FacePair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 8, ClearPair
    EndTile

    StartTile RightVJoinBottom
    TileLine 1, LightPair, LightPair, LightClear, ClearShade
    TileLine 1, FacePair, FacePair, FacePair, FaceShade
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    TileLine 2, ClearPair, ClearPair, ClearPair, ClearShade
    EndTile

    StartTile BottomInsetLeft
    TileLine 1, LightClear, ClearLight, LightPair, LightPair
    TileLine 2, LightClear, ClearPair, ClearPair, ClearPair
    defs 4, ShadePair
    defs 16, GapPair
    EndTile

    StartTile BottomInsetH
    defs 4, LightPair
    defs 8, ClearPair
    defs 4, ShadePair
    defs 16, GapPair
    EndTile

    StartTile BottomInsetRight
    TileLine 1, LightPair, LightPair, LightClear, ShadeGap
    TileLine 2, ClearPair, ClearPair, ClearPair, ShadeGap
    TileLine 1, ShadePair, ShadePair, ShadePair, ShadeGap
    defs 16, GapPair
    EndTile

    StartTile DoubleVBottom
    TileLine 3, GapLight, FaceClear, ClearPair, ClearPair
    TileLine 1, GapShade, ShadePair, ShadePair, ShadePair
    defs 16, GapPair
    EndTile

    StartTile BottomH
    defs 12, ClearPair
    defs 4, ShadePair
    defs 16, GapPair
    EndTile

    StartTile CornerBR
    TileLine 3, ClearPair, ClearPair, ClearPair, ClearShade
    defs 4, ShadePair
    defs 16, GapPair
    EndTile

; Loading starts on an odd column. Leave both outer half-tiles transparent.
    StartTile LoadTL
    TileLine 1, ClearPair, ClearPair, LightPair, LightPair
    TileLine 7, ClearPair, ClearPair, LightClear, ClearPair
    EndTile
    StartTile LoadTop
    defs 4,LightPair
    defs 28,ClearPair
    EndTile
    StartTile LoadTR
    TileLine 1, LightPair, LightPair, ClearPair, ClearPair
    TileLine 7, ClearPair, ClearShade, ClearPair, ClearPair
    EndTile
    StartTile LoadLeft
    TileLine 8, ClearPair, ClearPair, LightClear, ClearPair
    EndTile
    StartTile LoadRight
    TileLine 8, ClearPair, ClearShade, ClearPair, ClearPair
    EndTile
    StartTile LoadBL
    TileLine 7, ClearPair, ClearPair, LightClear, ClearPair
    TileLine 1, ClearPair, ClearPair, ShadePair, ShadePair
    EndTile
    StartTile LoadBottom
    defs 28,ClearPair
    defs 4,ShadePair
    EndTile
    StartTile LoadBR
    TileLine 7, ClearPair, ClearShade, ClearPair, ClearPair
    TileLine 1, ShadePair, ShadePair, ClearPair, ClearPair
    EndTile

    StartTile JoinLenRight
    defs 4, LightPair
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, ClearPair
    TileLine 1, ShadeClear, ClearPair, ClearPair, ClearPair
    EndTile

    StartTile JoinInsetTL
    defs 4, LightPair
    defs 4, ClearPair
    defs 4, ShadePair
    defs 8, GapPair
    defs 4, LightPair
    defs 4, ClearPair
    TileLine 1, ClearPair, ClearShade, ShadePair, ShadePair
    EndTile

    StartTile LenBL
    TileLine 1, ClearPair, ClearPair, ClearPair, ClearLight
    defs 28, ClearPair
    EndTile

    StartTile LenBR
    TileLine 1, LightClear, ClearPair, ClearPair, ClearPair
    defs 28, ClearPair
    EndTile

; Raised 12px buttons touching a recessed 24px field.
    StartTile StepLeft
    defs 4,LightPair
    TileLine 6,LightClear,ClearPair,ClearPair,ClearPair
    defs 4,ShadePair
    EndTile
    StartTile StepJoinLeft
    TileLine 1,LightPair,LightClear+Shade,ShadePair,ShadePair
    TileLine 6,ClearPair,ClearShade,ClearPair,ClearPair
    TileLine 1,ShadePair,ShadePair,LightPair,LightPair
    EndTile
    StartTile StepWell
    defs 4,ShadePair
    defs 24,ClearPair
    defs 4,LightPair
    EndTile
    StartTile StepJoinRight
    TileLine 1,ShadePair,ShadePair,LightPair,LightPair
    TileLine 6,ClearPair,ClearPair,LightClear,ClearPair
    TileLine 1,LightPair,LightPair,ShadePair,ShadePair
    EndTile
    StartTile StepRight
    TileLine 1,LightPair,LightPair,LightPair,LightClear+Shade
    TileLine 6,ClearPair,ClearPair,ClearPair,ClearShade
    defs 4,ShadePair
    EndTile
    StartTile ButtonMiddle
    defs 4,LightPair
    defs 24,ClearPair
    defs 4,ShadePair
    EndTile
    StartTile ButtonRightHalf
    TileLine 1,LightPair,LightClear+Shade,ClearPair,ClearPair
    TileLine 6,ClearPair,ClearShade,ClearPair,ClearPair
    TileLine 1,ShadePair,ShadePair,ClearPair,ClearPair
    EndTile
    StartTile ButtonDownLeft
    defs 4,ShadePair
    TileLine 6,ShadeClear,ClearPair,ClearPair,ClearPair
    defs 4,LightPair
    EndTile
    StartTile ButtonDownRightHalf
    TileLine 1,ShadePair,ShadeClear+Light,ClearPair,ClearPair
    TileLine 6,ClearPair,ClearLight,ClearPair,ClearPair
    TileLine 1,LightPair,LightPair,ClearPair,ClearPair
    EndTile
    StartTile ButtonDownRight
    TileLine 1,ShadePair,ShadePair,ShadePair,ShadeClear+Light
    TileLine 6,ClearPair,ClearPair,ClearPair,ClearLight
    defs 4,LightPair
    EndTile
    StartTile ButtonLeftHalf
    TileLine 1,ClearPair,ClearPair,LightPair,LightPair
    TileLine 6,ClearPair,ClearPair,LightClear,ClearPair
    TileLine 1,ClearPair,ClearPair,ShadePair,ShadePair
    EndTile
    StartTile ButtonDownLeftHalf
    TileLine 1,ClearPair,ClearPair,ShadePair,ShadePair
    TileLine 6,ClearPair,ClearPair,ShadeClear,ClearPair
    TileLine 1,ClearPair,ClearPair,LightPair,LightPair
    EndTile

; Unused T0 rows 0..4. The following 40 bytes per row restore the pattern.
    org #4000
    dw LoadTL
    dup LoadingInner/2
    dw LoadTop
    edup
    dw LoadTR
loadRow = 1
    dup LoadingHeight-2
    org #4000+loadRow*256
    dw LoadLeft
    defs LoadingInner,0
    dw LoadRight
loadRow = loadRow+1
    edup
    org #4000+loadRow*256
    dw LoadBL
    dup LoadingInner/2
    dw LoadBottom
    edup
    dw LoadBR

; Visible grid: 45 words per row. DMA variants stay in hardware bytes 0..127.
GridWidth equ 45
GridHeight equ 36
GridStride equ GridWidth*2
    org #8000
PanelGrid:
    defs GridStride*GridHeight,0
    macro GridRow rowIndex
    org PanelGrid+rowIndex*GridStride
    endm
    macro TileRun count, value
    dup count
    dw value
    edup
    endm

    GridRow 0
    dw CornerTL
    TileRun 30, TopH
    dw CornerTR
    dw DoubleVTop
    TileRun 11, TopH
    dw RightTop
    assert $ == PanelGrid+1*GridStride

    GridRow 1
    dw LeftV
    TileRun 12, 0
    dw InsetTL
    TileRun 17, InsetTopH
    dw InsetTRAtGap
    dw DoubleV
    TileRun 11, 0
    dw RightV
    assert $ == PanelGrid+2*GridStride

    GridRow 2
    dw LeftV
    TileRun 24, 0
    dw RightVStart
    TileRun 5, ShadeH
    dw ShadeEndAtGap
    dw DoubleV
    TileRun 11, 0
    dw RightV
    assert $ == PanelGrid+3*GridStride

    GridRow 3
    dw LeftV
    TileRun 24, 0
    dw RightV
    TileRun 5, 0
    dw InsetRightAtGap
    dw DoubleV
    TileRun 11, 0
    dw RightV
    assert $ == PanelGrid+4*GridStride

    GridRow 4
    dw DoubleHLeft,DoubleH,DoubleH,JoinToTL
    TileRun 21, JoinToTop
    dw JoinFromRightToTop
    TileRun 5, JoinBottomToTop
    dw DoubleHInsetRight
    dw JoinAtDoubleV
    TileRun 11, JoinToTop
    dw JoinAtRightV
    assert $ == PanelGrid+5*GridStride

    GridRow 5
    dw LeftV,0,0,InsetLeftV
    TileRun 27, 0
    dw InsetRightAtGap
    dw DoubleVShade
    TileRun 11, 0
    dw RightVLight
    assert $ == PanelGrid+6*GridStride

    org #4000+13*256
    dw DoubleVLightBoth
    TileRun 4, LightBothH
    dw LightToHalfH
    TileRun 6, LightBothH
    dw RightVLightBoth
    dw DoubleVLightShade
    TileRun 4, LightShadeH
    dw LightToHalfH
    TileRun 6, LightBothH
    dw RightVLightBoth
    dw DoubleVLightBoth
    TileRun 4, LightBothH
    dw LightToHalfShade
    TileRun 6, LightShadeH
    dw RightVLightShade
    GridRow 6
    dw LeftV,0,0,InsetLeftV
    TileRun 27, 0
    dw InsetRightAtGap
    dw DoubleVLightBoth
    TileRun 4, LightBothH
    dw LightToHalfH
    TileRun 6, LightBothH
    dw RightVLightBoth
    assert $ == PanelGrid+7*GridStride

    org #4000+14*256
    dw DoubleVLightLeft,0,0,0,RightV,InsetRightV
    TileRun 6, 0
    dw RightVShadeLeft
    dw DoubleVShade,0,0,0,LightRightEdge,InsetRightV
    TileRun 6, 0
    dw RightVShadeLeft
    dw DoubleVLightLeft,0,0,0,RightV,ShadeCenterV
    TileRun 6, 0
    dw RightVLight
    GridRow 7
    dw DoubleHLeft,DoubleH,DoubleH,JoinFromBL,JoinBottomToRight,JoinBottomToTop,JoinBottomToTop,JoinBottomToTR
    TileRun 23, JoinFromBottom
    dw JoinInsetAtGap
    dw DoubleVLightLeft,0,0,0,RightV,InsetRightV
    TileRun 6, 0
    dw RightVShadeLeft
    assert $ == PanelGrid+8*GridStride

    org #4000+15*256
    dw JoinShadeDoubleV
    TileRun 4, JoinShadeH
    dw JoinHalfShade
    TileRun 6, JoinShadeH
    dw JoinShadeRightV
    dw JoinLightDoubleV
    TileRun 4, JoinLightH
    dw JoinHalfShade
    TileRun 6, JoinShadeH
    dw JoinShadeRightV
    dw JoinShadeDoubleV
    TileRun 4, JoinShadeH
    dw JoinHalfLight
    TileRun 6, JoinLightH
    dw JoinLightRightV
    GridRow 8
    dw LeftV,0,0,0,RightV,0,0,InsetRightV
    TileRun 23, 0
    dw RightVGap
    dw JoinShadeDoubleV
    TileRun 4, JoinShadeH
    dw JoinHalfShade
    TileRun 6, JoinShadeH
    dw JoinShadeRightV
    assert $ == PanelGrid+9*GridStride

    org #4000+9*256
    dw LeftV,0,0,0,RightV,0,LightTL,LightEndH
    TileRun 23, 0
    dw RightVGap
    dw LeftV,0,0,0,RightV,0,LightTL,LightEndH,0,0,LenBL,LightTopH,LenBR
    TileRun 5, 0
    dw 0,InsetLeftV
    TileRun 11, 0
    dw InsetRightAtGap
    GridRow 9
    dw LeftV,0,0,0,RightV,0,LightTL,LightEndH
    TileRun 23, 0
    dw RightVGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+10*GridStride

    org #4000+10*256
    dw LeftV,0,0,0,RightV,0,LeftV
    TileRun 24, 0
    dw RightVGap
    dw LeftV,0,0,0,RightV,0,LeftV
    TileRun 11, 0
    dw 0,InsetLeftV
    TileRun 11, 0
    dw InsetRightAtGap
    GridRow 10
    dw LeftV,0,0,0,RightV,0,LeftV
    TileRun 24, 0
    dw RightVGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+11*GridStride

    org #4000+11*256
    dw ShadeBL,ShadeH,ShadeH,ShadeH,ShadeFromRight,LightShadeH,ShadeFromLeft
    TileRun 24, ShadeH
    dw ShadeBRGap
    dw LeftV,0,0,0,RightV,0,LeftV
    TileRun 11, 0
    dw 0,InsetLeftV
    TileRun 11, 0
    dw InsetRightAtGap
    GridRow 11
    dw ShadeBL,ShadeH,ShadeH,ShadeH,ShadeFromRight,LightShadeH,ShadeFromLeft
    TileRun 24, ShadeH
    dw ShadeBRGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+12*GridStride

    org #4000+12*256
    TileRun 31, LightBottomH
    dw LightBRGap
    dw DoubleHLeft,DoubleH,DoubleH,DoubleH,JoinBeforeValue,JoinFromBottom,JoinAfterValue
    TileRun 11, DoubleH
    dw DoubleH,JoinFromBL
    TileRun 11, JoinFromBottom
    dw JoinInsetAtGap
    GridRow 12
    TileRun 31, LightBottomH
    dw LightBRGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+13*GridStride

    GridRow 13
    dw LeftVInsetTL
    TileRun 30, ShadeH
    dw ShadeEndAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+14*GridStride

    GridRow 14
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+15*GridStride

    GridRow 15
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+16*GridStride

    GridRow 16
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+17*GridStride

    ; Scope divider source for row 23
    org #4000+16*256
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap,LeftVInsetFill
    TileRun 30, FillBottom
    dw RightVInsetFill

    ; Default and MOD viewport templates, 32 tiles each
    org #4000+17*256
    dup 19
    if ($-#4000)/256 == 30
    dw DoubleHInsetLeft
    TileRun 30, DoubleHInset
    dw DoubleHInsetRight
    elseif ($-#4000)/256 == 35
    dw BottomInsetLeft
    TileRun 30, BottomInsetH
    dw BottomInsetRight
    else
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    endif
    if ($-#4000)/256 == 26
    dw DoubleHInsetLeft
    TileRun 30, DoubleHInset
    dw DoubleHInsetRight
    elseif ($-#4000)/256 == 35
    dw BottomInsetLeft
    TileRun 30, BottomInsetH
    dw BottomInsetRight
    else
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    endif
    assert ($ & 255) == 128
    org $+128
    edup
    GridRow 17
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+18*GridStride

    GridRow 18
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+19*GridStride

    GridRow 19
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+20*GridStride

    GridRow 20
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+21*GridStride

    GridRow 21
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+22*GridStride

    GridRow 22
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+23*GridStride

    GridRow 23
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+24*GridStride

    GridRow 24
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+25*GridStride

    GridRow 25
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+26*GridStride

    GridRow 26
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+27*GridStride

    GridRow 27
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+28*GridStride

    GridRow 28
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+29*GridStride

    GridRow 29
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+30*GridStride

    GridRow 30
    dw DoubleHInsetLeft
    TileRun 30, DoubleHInset
    dw DoubleHInsetRight
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+31*GridStride

    GridRow 31
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+32*GridStride

    GridRow 32
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVInsetLeft
    TileRun 11, 0
    dw RightVInsetRight
    assert $ == PanelGrid+33*GridStride

    GridRow 33
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleVJoinBottom
    TileRun 11, JoinBottomH
    dw RightVJoinBottom
    assert $ == PanelGrid+34*GridStride

    GridRow 34
    dw LeftVInsetLeft
    TileRun 30, 0
    dw InsetRightAtGap
    dw DoubleV
    TileRun 11, 0
    dw RightV
    assert $ == PanelGrid+35*GridStride

    GridRow 35
    dw BottomInsetLeft
    TileRun 30, BottomInsetH
    dw BottomInsetRight
    dw DoubleVBottom
    TileRun 11, BottomH
    dw CornerBR
    assert $ == PanelGrid+36*GridStride
; AY and tracker header sources in T0. MOD, XM and S3M share the meter.
gridY = 7
    dup 2
    org #4000+gridY*256
gridX = 0
    dup 32
    dw {PanelGrid+gridY*GridStride+gridX*2}
gridX = gridX+1
    edup
gridY = gridY+1
    edup
    org #4000+7*256+64
    dw DoubleHLeft,DoubleH,DoubleH,JoinFromBL,JoinBottomToRight,JoinBottomToTop,JoinBottomToTop,JoinBottomToTR
    dw JoinFromBottom,JoinFromBottom,JoinBottomToRight,JoinBottomToTop,JoinLenRight
    TileRun 5, JoinFromBottom
    dw JoinFromBottom,JoinInsetTL
    TileRun 11, JoinBottomToTop
    dw DoubleHInsetRight
    org #4000+8*256+64
    dw LeftV,0,0,0,RightV,0,0,InsetRightV,0,0,RightV,0,LeftV
    TileRun 5, 0
    dw 0,InsetLeftV
    TileRun 11, 0
    dw InsetRightAtGap

; Pack the grid into T1 memory at assembly time.
gridY = 0
    dup GridHeight
    org #4000+gridY*256+128
gridX = 0
    dup GridWidth
    dw {PanelGrid+gridY*GridStride+gridX*2}
gridX = gridX+1
    edup
gridY = gridY+1
    edup
    savebin "build/panels.bin",#4000,#4000

; One DMA rectangle. The second half restores the regular panel grid.
gridY = 7
    dup 29
    org #9000+(gridY-7)*256
    if gridY == 7
    dw DoubleHLeft
    TileRun 30,DoubleH
    dw DoubleHRight
    elseif gridY == 8
    dw LeftV
    TileRun 30,0
    dw RightVGap
    elseif gridY == 9
    dw LeftVInsetTL
    TileRun 30,ShadeH
    dw ShadeEndAtGap
    elseif gridY == 35
    dw BottomInsetLeft
    TileRun 30,BottomInsetH
    dw BottomInsetRight
    else
    dw LeftVInsetLeft
    TileRun 30,0
    dw InsetRightAtGap
    endif
gridX = 0
    dup 32
    dw {PanelGrid+gridY*GridStride+gridX*2}
gridX = gridX+1
    edup
    defs 128,0
gridY = gridY+1
    edup
    org #9080
    dw StepLeft,StepJoinLeft,StepWell,StepWell,StepJoinRight,StepRight
    org #9180
    dup 4
    dw StepLeft,ButtonMiddle,ButtonMiddle,ButtonMiddle,ButtonRightHalf
    edup
    org #9880
    defs 40,0
    dw ButtonDownLeft,StepWell,StepWell,StepWell,ButtonDownRightHalf
    ; Five 10-cell tabs at x=2,13,24,35,46. Odd starts take two half tiles.
    dup 5,selectedTab
    org #9280+selectedTab*256
    dup 5,tabIndex
    if tabIndex == selectedTab
        if tabIndex & 1
            dw ButtonDownLeftHalf,StepWell,StepWell,StepWell,StepWell,ButtonDownRightHalf
        else
            dw ButtonDownLeft,StepWell,StepWell,StepWell,ButtonDownRight
        endif
    else
        if tabIndex & 1
            dw ButtonLeftHalf,ButtonMiddle,ButtonMiddle,ButtonMiddle,ButtonMiddle,ButtonRightHalf
        else
            dw StepLeft,ButtonMiddle,ButtonMiddle,ButtonMiddle,StepRight
        endif
    endif
    edup
    dw 0,ButtonLeftHalf,StepRight
    assert $ == #9280+selectedTab*256+60
    edup
    org #9780
    dw ButtonLeftHalf,ButtonMiddle,ButtonMiddle,ButtonMiddle,ButtonRightHalf
    dw ButtonLeftHalf,ButtonMiddle,ButtonMiddle,ButtonMiddle,StepRight
    defs 10,0
    ; Setup uses the same frame, without the driver's dynamic button tiles.
    dup 29,row
    org #90c0+row*256
    dup 32,col
    dw {#9000+row*256+col*2}
    edup
    edup
    savebin "build/driver-map.bin",#9000,29*256
