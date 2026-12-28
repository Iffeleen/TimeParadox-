; ============================================================
;  timer.inc  -  Ifreet  (I3 countdown)
;  The PC counts about 18.2 ticks every second.
;  seconds = ticks / 18.2 = ticks * 10 / 182
; ============================================================
starttick DW 0          ; tick number when the game started

; ------------------------------------------------------------
; TIMER_START : begin the 300 second countdown
;   IN  : nothing      OUT : nothing
;   USES: AH = 00h read ticks, CX:DX = ticks (we keep DX)
; ------------------------------------------------------------
TIMER_START proc
    push ax
    push cx
    push dx
    mov ah, 00h
    int 1Ah             ; CX:DX = ticks since midnight
    mov starttick, dx
    mov timeleft, 300
    pop dx
    pop cx
    pop ax
    ret
TIMER_START endp

; ------------------------------------------------------------
; TIMER_TICK : update timeleft. MOUSE_CLICK calls it all the time.
;   IN  : nothing
;   OUT : CF = 1 time is over, CF = 0 still time
;   USES: DX = ticks now
;         AX = ticks passed, then seconds passed
;         BX = 10, then 182, then seconds left
;         DX:AX = 32-bit answer of MUL, used by DIV
;   shortcut: a game that runs across midnight shows a wrong
;   time, because the tick count restarts. Play before 23:55.
; ------------------------------------------------------------
TIMER_TICK proc
    push ax
    push bx
    push cx
    push dx

    mov ah, 00h
    int 1Ah             ; DX = ticks now (low part)
    mov ax, dx
    sub ax, starttick   ; AX = ticks passed
    mov bx, 10
    mul bx              ; DX:AX = ticks * 10
    mov bx, 182
    div bx              ; AX = seconds passed

    cmp ax, 300
    jae tt_over
    mov bx, 300
    sub bx, ax          ; BX = seconds left
    cmp bx, timeleft
    je  tt_same         ; same second, nothing to draw
    mov timeleft, bx
    call HIDE_MOUSE
    call SHOW_TIME      ; Eshika: writes timeleft in the bar
    call SHOW_MOUSE
tt_same:
    clc                 ; CF = 0 still time
    jmp tt_done
tt_over:
    mov timeleft, 0     ; END_SCREEN shows Trapped Forever for 0
    stc                 ; CF = 1 time is over
tt_done:
    pop dx
    pop cx
    pop bx
    pop ax
    ret
TIMER_TICK endp
