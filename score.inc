; ============================================================
;  score.inc  -  Ifreet  (I4 score)
;  USE_HINT is in room2.inc and ROOM_SOLVED is in screen.inc.
; ============================================================

; ------------------------------------------------------------
; ADD_SCORE : add or take away points, never below 0
;   IN  : AX = points (100, or -10, or -20)
;   OUT : score (variable)
;   USES: AX = new score
; ------------------------------------------------------------
ADD_SCORE PROC
    push ax
    add ax, score         ; AX = old score + points
    cmp ax, 0
    jge as_save           ; JGE is a signed compare, so -10 works
    mov ax, 0             ; below 0 becomes 0
as_save:
    mov score, ax
    pop ax
    ret
ADD_SCORE ENDP

; ------------------------------------------------------------
; WRONG_ANSWER : take 10 points and show a red message
;   IN  : SI = address of the message
;   OUT : nothing
;   USES: AX = -10 for ADD_SCORE, BL = colour for SHOW_MSG
; ------------------------------------------------------------
WRONG_ANSWER PROC
    push ax
    push bx
    mov ax, -10
    call ADD_SCORE
    mov bl, CLR_BAD
    call SHOW_MSG         ; Eshika: message on row 24, new score in the bar
    pop bx
    pop ax
    ret
WRONG_ANSWER ENDP
