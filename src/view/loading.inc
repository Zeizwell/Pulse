LoadingX equ 13
LoadingY equ 16
LoadingWidth equ 38
LoadingHeight equ 5
LoadingInner equ LoadingWidth-2
LoadingStride equ LoadingWidth+2
    assert LoadingX*2+LoadingWidth == 64 && (LoadingX & 1)
