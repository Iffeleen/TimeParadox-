; ============================================================
; room2.inc  -  Eshika  (E4 Room 2: Broken Timeline)
; ============================================================

; ROOM2: play the room.
; out: DL = 0 if solved, 2 if EXIT was clicked
;      carry flag = 1 if time ran out
ROOM2 PROC
    push ax
    push bx
    push cx
    push si
    push di
    push dx
    mov room, 2
    mov hintused, 0       ; one hint for each room
    call HIDE_MOUSE
    mov di, offset r2_page
    call ROOM_TOP
    mov si, offset r2_panel
    mov bl, CLR_LINE
    call DRAW_FRAME
    mov bl, setno         ; BX = setno * 2, for the word tables
    mov bh, 0
    shl bx, 1
    mov si, r2_lines[bx]
    mov ax, r2_answers[bx]
    mov r2_answer, ax
    mov ax, r2_hints[bx]
    mov r2_hint, ax
    mov dh, 6
    mov bl, CLR_TITLE
    call PRINT_CENTER     ; the sequence
    call SHOW_MOUSE
r2_loop:
    mov cl, 3             ; up to three digits, so the length gives no clue
    call KEYPAD
    jc r2_timeout
    cmp dl, 1
    je r2_ask
    cmp dl, 2
    je r2_leave
    cmp ax, r2_answer
    je r2_right

    mov ax, -10           ; wrong answer
    call ADD_SCORE
    mov si, offset r2_wrong
    mov bl, CLR_BAD
    call SHOW_MSG
    jmp r2_loop

r2_ask:
    mov si, r2_hint
    call USE_HINT
    jmp r2_loop

r2_right:
    mov bl, 10            ; clue = last digit = remainder of answer / 10
    div bl                ; AH = remainder
    mov clue2, ah
    mov ax, 100
    call ADD_SCORE
    mov al, clue2
    call ROOM_SOLVED
    jc r2_timeout
    pop dx
    mov dl, 0
    clc
    jmp r2_end
r2_leave:
    pop dx
    mov dl, 2
    clc
    jmp r2_end
r2_timeout:
    pop dx
    mov dl, 2
    stc
r2_end:
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret
ROOM2 ENDP

; USE_HINT: show a hint and take 20 points, but only once in a room.
; in: SI = hint text
USE_HINT PROC
    push ax
    push bx
    push si
    mov bl, CLR_HINT
    cmp hintused, 0
    je hint_ok
    mov si, offset txt_nohint
    jmp hint_show
hint_ok:
    mov hintused, 1
    mov ax, -20
    call ADD_SCORE
hint_show:
    call SHOW_MSG
    pop si
    pop bx
    pop ax
    ret
USE_HINT ENDP
txt_nohint DB 'You already used the hint for this room.', 0

r2_1  DB 'THE BROKEN TIMELINE', 0
r2_2  DB 'The years on the wall are out of order, and one of them is missing.', 0
r2_3  DB 'Find the missing number to repair the timeline.', 0
r2_z  DB 0
r2_page DW offset r2_1
        DW offset r2_2
        DW offset r2_3
        DW offset r2_z
        DW 0
r2_panel DB 20, 5, 59, 7

; the three puzzle sets (setno = 0, 1, 2)
r2_answers DW 40, 13, 54
r2_lines   DW offset r2_line_a
           DW offset r2_line_b
           DW offset r2_line_c
r2_hints   DW offset r2_hint_a
           DW offset r2_hint_b
           DW offset r2_hint_c
r2_line_a  DB '5    10    20    ?    80', 0
r2_line_b  DB '2    3    5    8    ?    21', 0
r2_line_c  DB '2    6    18    ?    162', 0
r2_hint_a  DB 'Hint: how do you get from 5 to 10, and from 10 to 20?', 0
r2_hint_b  DB 'Hint: look at two neighbours together, then at the next number.', 0
r2_hint_c  DB 'Hint: every number is the one before it, multiplied. By what?', 0
r2_wrong   DB 'That does not fit the timeline. -10 points. Try again.', 0

r2_answer DW 0            ; answer of the set in play
r2_hint   DW 0            ; hint of the set in play
