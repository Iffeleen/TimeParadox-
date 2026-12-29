; ============================================================
; room3.inc  -  Eshika  (E5 Room 3: Word Chain)
; ============================================================

; ROOM3: play the room.
; out: DL = 0 if solved, 2 if EXIT was clicked
;      carry flag = 1 if time ran out
ROOM3 PROC
    push ax
    push bx
    push cx
    push si
    push di
    push dx
    mov room, 3
    mov hintused, 0
    mov bl, setno
    mov bh, 0
    shl bx, 1
    mov ax, r3_sets[bx]   ; address of the seven words of this set
    mov r3_words, ax
    call R3_RESET
    call HIDE_MOUSE
    mov di, offset r3_page
    call ROOM_TOP
    mov si, offset r3_panel
    mov bl, CLR_LINE
    call DRAW_FRAME
    mov si, offset r3_hint
    mov bl, CLR_HINT
    call DRAW_BUTTON
    mov si, offset r3_clear
    mov bl, CLR_BTN
    call DRAW_BUTTON
    mov si, offset r3_exit
    mov bl, CLR_BAD
    call DRAW_BUTTON
    call R3_DRAW
    call SHOW_MOUSE
r3_loop:
    call MOUSE_CLICK      ; Ifreet: CL = column, CH = row, carry = time out
    jnc r3_in_time
    jmp r3_timeout        ; a JC cannot jump this far (127 bytes at most)
r3_in_time:
    mov di, offset r3_list
    call FIND_BUTTON      ; 0 to 5 = word tiles, 6 hint, 7 clear, 8 exit
    cmp al, 5
    jbe r3_tile
    cmp al, 6
    je r3_ask
    cmp al, 7
    je r3_restart
    cmp al, 8
    jne r3_loop           ; clicked on empty space
    jmp r3_leave

r3_tile:
    mov cl, al            ; keep the tile number in CX
    mov ch, 0
    call R3_PICK          ; AL = 0 good, 1 wrong word, 2 already used
    cmp al, 1
    je r3_bad
    cmp al, 2
    je r3_again
    call HIDE_MOUSE
    call R3_SHOW_TILE     ; only this tile and the chain have changed
    call R3_ADD_WORD
    call SHOW_MOUSE
    cmp r3_count, 4
    je r3_right
    mov si, offset box_msg ; wipe an old message
    mov bl, CLR_BACK
    call DRAW_BOX
    jmp r3_loop
r3_bad:
    mov ax, -10
    call ADD_SCORE
    mov si, offset r3_wrong
    mov bl, CLR_BAD
    call SHOW_MSG
    jmp r3_loop
r3_again:
    mov si, offset r3_used_msg
    mov bl, CLR_HINT
    call SHOW_MSG
    jmp r3_loop

r3_ask:
    call R3_LAST          ; AL = last letter of the chain
    mov r3_hint_letter, al
    mov si, offset r3_hint_msg
    call USE_HINT
    jmp r3_loop

r3_restart:
    call R3_RESET
    call HIDE_MOUSE
    call R3_DRAW
    call SHOW_MOUSE
    mov si, offset r3_cleared
    mov bl, CLR_BACK
    call SHOW_MSG
    jmp r3_loop

r3_right:
    mov si, r3_chain[8]   ; the fifth word of the chain
    call STR_LEN          ; clue = number of letters in it
    mov clue3, al
    mov ax, 100
    call ADD_SCORE
    mov al, clue3
    call ROOM_SOLVED
    jc r3_timeout
    pop dx
    mov dl, 0
    clc
    jmp r3_end
r3_leave:
    pop dx
    mov dl, 2
    clc
    jmp r3_end
r3_timeout:
    pop dx
    mov dl, 2
    stc
r3_end:
    pop di
    pop si
    pop cx
    pop bx
    pop ax
    ret
ROOM3 ENDP

; R3_RESET: empty the chain (only the first word stays) and free all tiles.
R3_RESET PROC
    push ax
    push bx
    mov r3_count, 0
    mov bx, r3_words
    mov ax, [bx]          ; the first word of the set
    mov r3_chain[0], ax
    mov bx, 0
r3_free:
    mov r3_used[bx], 0
    inc bx
    cmp bx, 6
    jb r3_free
    pop bx
    pop ax
    ret
R3_RESET ENDP

; R3_LAST: last letter of the last word in the chain.   out: AL = letter
R3_LAST PROC
    push bx
    push si
    mov bl, r3_count
    mov bh, 0
    shl bx, 1
    mov si, r3_chain[bx]  ; address of the last word
r3_seek:
    inc si
    cmp byte ptr [si], 0
    jne r3_seek
    mov al, [si-1]        ; the letter just before the 0
    pop si
    pop bx
    ret
R3_LAST ENDP

; R3_PICK: try to add a tile to the chain.
; in:  AL = tile number (0 to 5)
; out: AL = 0 added, 1 wrong word, 2 already used
R3_PICK PROC
    push bx
    push cx
    push si
    mov bl, al
    mov bh, 0
    cmp r3_used[bx], 1
    je r3_pick_used
    mov cx, bx            ; keep the tile number
    shl bx, 1
    add bx, 2             ; skip the first word of the set
    add bx, r3_words
    mov si, [bx]          ; SI = the clicked word
    call R3_LAST          ; AL = last letter of the previous word
    cmp al, [si]          ; same as the first letter of this word?
    jne r3_pick_wrong
    mov bx, cx
    mov r3_used[bx], 1
    inc r3_count
    mov bl, r3_count
    mov bh, 0
    shl bx, 1
    mov r3_chain[bx], si  ; add the word to the chain
    mov al, 0
    jmp r3_pick_end
r3_pick_wrong:
    mov al, 1
    jmp r3_pick_end
r3_pick_used:
    mov al, 2
r3_pick_end:
    pop si
    pop cx
    pop bx
    ret
R3_PICK ENDP

; R3_DRAW: draw the chain and the six tiles.
R3_DRAW PROC
    push cx
    call R3_SHOW_CHAIN
    mov cx, 0             ; CX = tile number, 0 to 5
r3_each_tile:
    call R3_SHOW_TILE
    inc cx
    cmp cx, 6
    jb r3_each_tile
    pop cx
    ret
R3_DRAW ENDP

; R3_SHOW_TILE: draw one tile, green if it is used.   in: CX = tile number
R3_SHOW_TILE PROC
    push ax
    push bx
    push si
    push di
    mov bx, cx
    mov al, r3_used[bx]
    shl bx, 1
    mov si, r3_list[bx]   ; the box of the tile
    add bx, 2
    add bx, r3_words
    mov di, [bx]          ; the word of the tile
    mov bl, CLR_BTN
    cmp al, 0
    je r3_paint
    mov bl, CLR_GOOD
r3_paint:
    call DRAW_LABEL
    pop di
    pop si
    pop bx
    pop ax
    ret
R3_SHOW_TILE ENDP

; R3_SHOW_CHAIN: draw an empty chain: the first word and four blanks.
R3_SHOW_CHAIN PROC
    push bx
    push si
    mov si, offset r3_inside
    mov bl, CLR_BACK
    call DRAW_BOX         ; wipe the old chain
    mov r3_col, 16
    mov si, r3_chain[0]
    call R3_PUT_WORD
    pop si
    pop bx
    ret
R3_SHOW_CHAIN ENDP

; R3_ADD_WORD: draw only the newest word of the chain. Faster than
; drawing the whole chain again.
R3_ADD_WORD PROC
    push bx
    push dx
    push si
    mov dh, 7
    mov dl, r3_col
    mov si, offset r3_arrow
    mov bl, CLR_INFO
    call PRINT_AT
    add r3_col, 3
    mov bl, r3_count
    mov bh, 0
    shl bx, 1
    mov si, r3_chain[bx]
    call R3_PUT_WORD
    pop si
    pop dx
    pop bx
    ret
R3_ADD_WORD ENDP

; R3_PUT_WORD: print a word at column r3_col, then the blanks that are left.
; in: SI = word
R3_PUT_WORD PROC
    push ax
    push bx
    push cx
    push dx
    push si
    mov dh, 7
    mov dl, r3_col
    mov bl, CLR_TITLE
    call STR_LEN
    mov cx, ax
    call PRINT_LEN
    add dl, cl            ; move past the word
    mov r3_col, dl
    mov al, 7             ; one text holds all the blanks. Each ' > ____'
    mul r3_count          ; is 7 letters, so skip 7 for each word found
    mov cx, 30            ; 28 letters and 2 spaces that wipe old blanks
    sub cx, ax
    mov si, offset r3_blanks
    add si, ax
    mov bl, CLR_BACK
    call PRINT_LEN
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret
R3_PUT_WORD ENDP
r3_col DB 16              ; column where the chain ends

r3_1  DB 'THE WORD CHAIN', 0
r3_2  DB 'Words from different timelines are scattered here. Click them in order.', 0
r3_3  DB 'The last letter of a word is the first letter of the next. Two are traps!', 0
r3_z  DB 0
r3_page DW offset r3_1
        DW offset r3_2
        DW offset r3_3
        DW offset r3_z
        DW 0
r3_panel  DB 12, 6, 67, 8
r3_inside DB 14, 7, 65, 7
r3_arrow  DB ' > ', 0
r3_blanks DB ' > ____ > ____ > ____ > ____  '

r3_wrong    DB 'That word does not connect. -10 points. Try again.', 0
r3_used_msg DB 'That word is already in the chain.', 0
r3_cleared  DB 'The chain is empty again.', 0
r3_hint_msg DB 'Hint: the next word starts with the letter '
r3_hint_letter DB 'X', 0

; the six tiles (their words come from the set) and the three buttons
r3_t0    DB 10, 10, 27, 12
r3_t1    DB 31, 10, 48, 12
r3_t2    DB 52, 10, 69, 12
r3_t3    DB 10, 14, 27, 16
r3_t4    DB 31, 14, 48, 16
r3_t5    DB 52, 14, 69, 16
r3_hint  DB 10, 20, 25, 22, 'HINT -20', 0
r3_clear DB 32, 20, 47, 22, 'CLEAR', 0
r3_exit  DB 54, 20, 69, 22, 'EXIT', 0
r3_list  DW offset r3_t0
         DW offset r3_t1
         DW offset r3_t2
         DW offset r3_t3
         DW offset r3_t4
         DW offset r3_t5
         DW offset r3_hint
         DW offset r3_clear
         DW offset r3_exit
         DW 0

; the three puzzle sets: the first word, then the six tiles, mixed
r3_sets  DW offset r3_set_a
         DW offset r3_set_b
         DW offset r3_set_c
r3_set_a DW offset w_clock
         DW offset w_reset
         DW offset w_moon
         DW offset w_year
         DW offset w_lamp
         DW offset w_time
         DW offset w_key
r3_set_b DW offset w_past
         DW offset w_round
         DW offset w_clock
         DW offset w_today
         DW offset w_dream
         DW offset w_hour
         DW offset w_year
r3_set_c DW offset w_hour
         DW offset w_key
         DW offset w_dawn
         DW offset w_yesterday
         DW offset w_relic
         DW offset w_moon
         DW offset w_clock

w_clock     DB 'CLOCK', 0
w_key       DB 'KEY', 0
w_year      DB 'YEAR', 0
w_reset     DB 'RESET', 0
w_time      DB 'TIME', 0
w_moon      DB 'MOON', 0
w_lamp      DB 'LAMP', 0
w_past      DB 'PAST', 0
w_today     DB 'TODAY', 0
w_round     DB 'ROUND', 0
w_dream     DB 'DREAM', 0
w_hour      DB 'HOUR', 0
w_relic     DB 'RELIC', 0
w_yesterday DB 'YESTERDAY', 0
w_dawn      DB 'DAWN', 0

r3_words DW 0             ; address of the set in play
r3_count DB 0             ; words added so far, 0 to 4
r3_used  DB 6 DUP(0)      ; 1 = this tile is in the chain
r3_chain DW 5 DUP(0)      ; addresses of the words in the chain
