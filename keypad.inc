; ============================================================
; keypad.inc  -  Eshika  (E3 number pad)
; ============================================================

; KEYPAD: let the player click a number.
; in:  CL = how many digits are allowed (1 to 4)
; out: AX = the number,  DL = 0 for ENTER, 1 for HINT, 2 for EXIT
;      carry flag = 1 if time ran out
; It uses rows 10 to 22. Row 24 is free for messages.
KEYPAD PROC
    push bx
    push cx
    push si
    push di
    push dx
    mov kp_max, cl
    mov kp_len, 0
    mov kp_text, 0        ; empty text
    mov di, offset kp_list
    push di               ; is the pad still on the screen (after a wrong
    push es               ; answer)? Then do not draw it again.
    mov dh, 18            ; look at the E of ENTER in video memory
    mov dl, 47
    call CELL_ADDR
    cmp byte ptr es:[di], 'E'
    pop es
    pop di
    je kp_show

    call HIDE_MOUSE
    mov bl, CLR_BTN
    mov cx, 28            ; each row of keys is one text of 28 letters
    mov dl, 26
    mov dh, 12
    mov si, offset kp_rows
kp_row:
    call PRINT_LEN
    add si, cx
    add dh, 2
    cmp dh, 18
    jbe kp_row
    mov bl, CLR_BACK      ; two black gaps make the three columns
    mov si, offset kp_gap1
    call DRAW_BOX
    mov si, offset kp_gap2
    call DRAW_BOX
    mov bl, CLR_GOOD
    mov si, offset kp_enter
    call DRAW_BUTTON
    mov bl, CLR_HINT
    mov si, offset kp_hint
    call DRAW_BUTTON
    mov bl, CLR_BAD
    mov si, offset kp_exit
    call DRAW_BUTTON
    call SHOW_MOUSE
kp_show:                  ; an empty display
    mov si, offset kp_box
    mov bl, CLR_HOVER
    call DRAW_BOX
kp_wait:
    call MOUSE_CLICK      ; Ifreet: CL = column, CH = row, carry = time out
    jc kp_timeout
    call FIND_BUTTON      ; AL = button number
    cmp al, 9
    jbe kp_digit          ; buttons 0 to 9 are the digits 0 to 9
    cmp al, 10
    je kp_clear
    cmp al, 11
    je kp_done
    cmp al, 12
    je kp_ask_hint
    cmp al, 13
    je kp_leave
    jmp kp_wait           ; clicked on empty space

kp_digit:
    mov bl, kp_len
    cmp bl, kp_max
    jae kp_wait           ; already full: ignore the extra digit
    mov bh, 0
    add al, '0'           ; 5 becomes '5'
    mov kp_text[bx], al
    mov kp_text[bx+1], 0  ; the text must end in 0
    inc kp_len
    push di               ; put only this digit on the display, straight
    push es               ; into video memory: fast, so no click is missed
    mov dh, 10
    mov dl, 38
    add dl, bl            ; BL = how many digits were there before
    call CELL_ADDR
    mov es:[di], al
    pop es
    pop di
    jmp kp_wait

kp_clear:
    mov kp_len, 0
    mov kp_text, 0
    jmp kp_show

kp_ask_hint:
    mov cl, 1
    jmp kp_return
kp_leave:
    mov cl, 2
kp_return:
    mov ax, 0
    pop dx
    mov dl, cl
    clc
    jmp kp_end

kp_timeout:
    mov ax, 0
    pop dx
    mov dl, 2
    stc
    jmp kp_end

kp_done:
    cmp kp_len, 0
    jne kp_number
    jmp kp_wait           ; nothing typed yet
kp_number:
    mov ax, 0             ; build the number: number = number * 10 + digit
    mov si, offset kp_text
    mov bx, 10
kp_build:
    mov cl, [si]
    cmp cl, 0
    je kp_built
    mul bx                ; AX = AX * 10 (DX becomes 0)
    sub cl, '0'           ; '5' becomes 5
    mov ch, 0
    add ax, cx
    inc si
    jmp kp_build
kp_built:
    pop dx
    mov dl, 0
    clc
kp_end:
    pop di
    pop si
    pop cx
    pop bx
    ret
KEYPAD ENDP

kp_max  DB 0
kp_len  DB 0
kp_text DB 5 DUP(0)
kp_rows DB '   1         2         3    '
        DB '   4         5         6    '
        DB '   7         8         9    '
        DB ' CLEAR       0       ENTER  '
kp_gap1 DB 34, 12, 35, 18
kp_gap2 DB 44, 12, 45, 18
kp_box  DB 26, 10, 53, 10

kp_0     DB 36, 18, 43, 18, '0', 0
kp_1     DB 26, 12, 33, 12, '1', 0
kp_2     DB 36, 12, 43, 12, '2', 0
kp_3     DB 46, 12, 53, 12, '3', 0
kp_4     DB 26, 14, 33, 14, '4', 0
kp_5     DB 36, 14, 43, 14, '5', 0
kp_6     DB 46, 14, 53, 14, '6', 0
kp_7     DB 26, 16, 33, 16, '7', 0
kp_8     DB 36, 16, 43, 16, '8', 0
kp_9     DB 46, 16, 53, 16, '9', 0
kp_clr   DB 26, 18, 33, 18, 'CLEAR', 0
kp_enter DB 46, 18, 53, 18, 'ENTER', 0
kp_hint  DB 10, 20, 25, 22, 'HINT -20', 0
kp_exit  DB 54, 20, 69, 22, 'EXIT', 0

; The order matters: button number 5 must be the digit 5.
kp_list DW offset kp_0
        DW offset kp_1
        DW offset kp_2
        DW offset kp_3
        DW offset kp_4
        DW offset kp_5
        DW offset kp_6
        DW offset kp_7
        DW offset kp_8
        DW offset kp_9
        DW offset kp_clr
        DW offset kp_enter
        DW offset kp_hint
        DW offset kp_exit
        DW 0
