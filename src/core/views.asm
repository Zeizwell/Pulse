; Сохраняем номер входа SDK. Единственная страница вида загружена при старте.
SwitchView
    or a
    ret z
    ld a,ERR_DEVICE
    ret
ViewDispatch
    jp VIEW_TICK