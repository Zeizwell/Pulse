; Original 16x16 transport geometry. One recessed outline, one bevel.
; Keep the face uniform all the way to the icon. No gradient bands.
    macro TransportButton ink,r0,r1,r2,r3
    ds 8,#11
    if ink == 8
    db #17
    ds 6,#77
    db #71
    else
    db #12
    ds 6,#22
    db #21
    endif
    dup 12,row
    if ink == 8
    db #17
    else
    db #12
    endif
    dup 6,pair
    if row < 2 || row >= 10
    IconPair ink,0,pair
    elseif row == 2 || row == 9
    IconPair ink,r0,pair
    elseif row == 3 || row == 8
    IconPair ink,r1,pair
    elseif row == 4 || row == 7
    IconPair ink,r2,pair
    else
    IconPair ink,r3,pair
    endif
    edup
    if ink == 8
    db #21
    else
    db #51
    endif
    edup
    if ink == 8
    db #17
    ds 6,#22
    db #21
    else
    db #12
    ds 6,#55
    db #51
    endif
    ds 8,#11
    endm
    macro IconPair ink,bits,col
    if ink == 8
    db #44+((bits>>(11-col*2))&1)*#40+((bits>>(10-col*2))&1)*4
    else
    db #bb+((bits>>(11-col*2))&1)*#30+((bits>>(10-col*2))&1)*3
    endif
    endm
    macro TransportSet ink
    TransportButton ink,#042,#0c6,#1ce,#3de ; previous
    TransportButton ink,#100,#180,#1e0,#1f8 ; play
    TransportButton ink,#198,#198,#198,#198 ; pause
    TransportButton ink,#000,#1f8,#1f8,#1f8 ; stop
    TransportButton ink,#420,#630,#738,#7bc ; next
    endm
    TransportSet 8
    TransportSet 14
