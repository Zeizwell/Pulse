; Таблицы FT2. Первые TR_COUNT полей идут в порядке кадров транспорта.
    macro UI_FIELD col,row,wid,hei,flags,handler,param
    db col,row,wid,hei,flags,PAGE_VIEW
    dw handler,0,param
    endm
Fields
    UI_FIELD TR_COL,TR_ROW,4,TR_H,FF_HAND,Bn_Ev,PreviousDesc
    UI_FIELD TR_COL+TR_STEP/4,TR_ROW,4,TR_H,FF_HAND,Bn_Ev,PlayDesc
    UI_FIELD TR_COL+2*TR_STEP/4,TR_ROW,4,TR_H,FF_HAND,Bn_Ev,PauseDesc
    UI_FIELD TR_COL+3*TR_STEP/4,TR_ROW,4,TR_H,FF_HAND,Bn_Ev,StopDesc
    UI_FIELD TR_COL+4*TR_STEP/4,TR_ROW,4,TR_H,FF_HAND,Bn_Ev,NextDesc
    UI_FIELD DriveX,6,DriveWidth,1,FF_BTN|FF_HAND,Bn_Ev,DriveDesc
    UI_FIELD FilterX,6,FilterWidth,1,FF_BTN|FF_HAND,Bn_Ev,FilterDesc
    UI_FIELD FileX,4,24,1,FF_HAND,Bn_Ev,ParentDesc
    UI_FIELD FileX,FileY,FileWidth,FileRows,FF_HAND,ListEvent,0
    UI_FIELD ScrollX,FileY,1,FileRows,FF_HAND,BarEvent,0
    UI_FIELD TrackerX,TabY,TrackerW,1,FF_HAND,Bn_Ev,TrackerDesc
    UI_FIELD ScopeX,TabY,ScopeW,1,FF_HAND,Bn_Ev,ScopeDesc
    db FLD_END
    macro UI_BTN descAction,caption
    dw descAction,caption
    db 0,0,0
    dw 0
    endm
PreviousDesc
    UI_BTN OnPrevious,0
NextDesc
    UI_BTN OnNext,0
PlayDesc
    UI_BTN OnPlay,0
PauseDesc
    UI_BTN OnPause,0
StopDesc
    UI_BTN OnStop,0
DriveDesc
    UI_BTN OnDrive,Drive0
FilterDesc
    UI_BTN OnFilter,FilterText
ParentDesc
    UI_BTN OnParent,0
TrackerDesc
    UI_BTN OnTracker,0
ScopeDesc
    UI_BTN OnScope,0
FilterText db "  Filter "
FilterExt db "All","  ",0

MenuFields
    UI_FIELD 0,0,90,36,0,MenuEvent,0
    db FLD_END
