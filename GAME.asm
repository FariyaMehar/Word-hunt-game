.model small
.stack 200h

.data
    grid_actual  DB 256 DUP(0)
    dictionary   DB "COMPUTER",0,"PROGRAM",0,"ASSEMBLY",0
                 DB "LANGUAGE",0,"ALGORITHM",0,"DATA",0
                 DB "NETWORK",0,"SOFTWARE",0,"HARDWARE",0
                 DB "KEY",0,"MONITOR",0,"MEMORY",0
                 DB "STORAGE",0,"CODE",0,"DEBUG",0
                 DB "SYNTAX",0,"ERROR",0,"BUG",0
                 DB "TEST",0,"FILE",0,"MENU",0
                 DB "MOUSE",0,"CLICK",0,"COPY",0
                 DB "SAVE",0,"OPEN",0,"YES",0,"NO",0
                 DB 0
    vowels       DB "AEIOU"
    consonants   DB "BCDFGHJKLMNPQRSTVWXYZ"
    quit_cmd     DB "QUIT",0
    title_msg    DB "===== WORD HUNT (16x16) =====",13,10,"$"
    instr_msg    DB "Find words. Type QUIT to end.",13,10
                 DB "Score: 3=3 4=5 5=7 6=10 7+=len*2",13,10,"$"
    grid_hdr     DB 13,10,"--- Grid ---",13,10,"$"
    prompt_msg   DB 13,10,"Word: $"
    valid_msg    DB " -> +$"
    pts_msg      DB " pts",13,10,"$"
    inv_msg      DB " -> Not in dict!",13,10,"$"
    nogrid_msg   DB " -> Not in grid!",13,10,"$"
    dup_msg      DB " -> Already used!",13,10,"$"
    short_msg    DB " -> Too short!",13,10,"$"
    life_lost_msg DB " -> Life lost!",13,10,"$"
    score_lbl    DB "Score: $"
    words_lbl    DB " Words: $"
    lives_lbl    DB " Lives: $"
    over_msg     DB 13,10,"=== GAME OVER ===",13,10,"$"
    fscore_lbl   DB "Final Score: $"
    found_lbl    DB "Words found: $"
    newline      DB 13,10,"$"
    score        DW 0
    words_count  DW 0
    lives        DB 3
    rand_seed    DW 0ABCDh
    player_words DB 2000 DUP(0)
    input_buf    DB 25, 0, 25 DUP(0) ; Corrected DOS buffer structure
    input_len    DW 0

.code
main PROC
    mov ax, @data
    mov ds, ax
    mov es, ax
    call generate_grid
    mov dx, OFFSET title_msg
    call print_str
    mov dx, OFFSET instr_msg
    call print_str
    ; Static grid: show once at game start only.
    call display_grid

game_loop:
    call display_status
    mov dx, OFFSET prompt_msg
    call print_str
    call read_input
    cmp input_len, 0
    je  game_loop
    call convert_upper
    call check_quit
    cmp al, 1
    je  game_over
    cmp input_len, 3
    jl  wg_short
    call find_in_dict
    cmp al, 0
    je  wg_bad
    call check_duplicate
    cmp al, 1
    je  g_dup
    call check_in_grid
    cmp al, 0
    je  wg_nogrid
    call calc_score
    add score, ax
    mov dx, OFFSET valid_msg
    call print_str
    call print_dec
    mov dx, OFFSET pts_msg
    call print_str
    call save_word
    inc words_count
    jmp game_loop

wg_short:
    mov dx, OFFSET short_msg
    call print_str
    jmp wrong_guess
wg_bad:
    mov dx, OFFSET inv_msg
    call print_str
    jmp wrong_guess
wg_nogrid:
    mov dx, OFFSET nogrid_msg
    call print_str
    jmp wrong_guess
g_dup:
    mov dx, OFFSET dup_msg
    call print_str
    jmp game_loop

wrong_guess:
    ; Unified wrong guess handler: lose one life for invalid guesses.
    dec lives
    mov dx, OFFSET life_lost_msg
    call print_str
    cmp lives, 0
    je  game_over
    jmp game_loop

game_over:
    mov dx, OFFSET over_msg
    call print_str
    mov dx, OFFSET fscore_lbl
    call print_str
    mov ax, score
    call print_dec
    mov dx, OFFSET newline
    call print_str
    mov dx, OFFSET found_lbl
    call print_str
    mov ax, words_count
    call print_dec
    mov dx, OFFSET newline
    call print_str
    call show_words
    mov ah, 4Ch
    mov al, 0
    int 21h
main ENDP

; --- HELPER FUNCTIONS ---

generate_grid PROC
push ax
push bx
push cx
push dx
push si
push di


    mov di, OFFSET grid_actual
    mov cx, 256
    mov al, 0
    rep stosb
    mov si, OFFSET dictionary
place:
    cmp BYTE PTR [si], 0
    je  fill_rand
    mov cx, 0
    push si
meas:
    cmp BYTE PTR [si], 0
    je  meas_done
    inc si
    inc cx
    jmp meas
meas_done:
    pop si
    mov ax, 16
    sub ax, cx
    inc ax
    call rand_range
    mov bx, ax
    mov ax, 16
    call rand_range
    mov dx, 16
    mul dx
    add ax, bx
    mov di, OFFSET grid_actual
    add di, ax
    push si
    PUSH cx 
    PUSH di
    mov bx, cx
chk:
    cmp BYTE PTR [di], 0
    jne busy
    inc di
    dec bx
    jnz chk
    pop di
    POP cx
    POP si
    push cx
cpyw:
    mov al, [si]
    mov [di], al
    inc si
    inc di
    loop cpyw
    pop cx
    inc si
    jmp place
busy:
    pop di
    POP cx
    POP si
skpw:
    cmp BYTE PTR [si], 0
    je  skpd
    inc si
    jmp skpw
skpd:
    inc si
    jmp place
fill_rand:
    mov di, OFFSET grid_actual
    mov cx, 256
floop:
    cmp BYTE PTR [di], 0
    jne fskip
    mov ax, 100
    call rand_range
    cmp ax, 30
    jl  pvowel
    mov ax, 21
    call rand_range
    mov bx, OFFSET consonants
    xlat
    mov [di], al
    jmp fskip
pvowel:
    mov ax, 5
    call rand_range
    mov bx, OFFSET vowels
    xlat
    mov [di], al
fskip:
    inc di
    loop floop
    pop di
    POP si
    POP dx
    POP cx
    POP bx
    POP ax
    ret
generate_grid ENDP

display_grid PROC
    push ax
    PUSH cx
    PUSH si
    mov dx, OFFSET grid_hdr
    call print_str
    mov si, OFFSET grid_actual
    mov cx, 16
rloop:
    push cx
    mov cx, 16
cloop:
    mov al, [si]
    call print_char
    mov al, ' '
    call print_char
    inc si
    loop cloop
    mov dx, OFFSET newline
    call print_str
    pop cx
    loop rloop
    pop si
    POP cx
    POP ax
    ret
display_grid ENDP

display_status PROC
    push ax
    PUSH dx
    mov dx, OFFSET score_lbl
    call print_str
    mov ax, score
    call print_dec
    mov dx, OFFSET words_lbl
    call print_str
    mov ax, words_count
    call print_dec
    mov dx, OFFSET lives_lbl
    call print_str
    xor ax, ax
    mov al, lives
    call print_dec
    mov dx, OFFSET newline
    call print_str
    pop dx 
    POP ax
    ret   
   
display_status ENDP

read_input PROC
    push ax 
    PUSH bx
    PUSH cx
    PUSH dx
    mov BYTE PTR input_buf, 24
    mov dx, OFFSET input_buf
    mov ah, 0Ah
    int 21h
    mov dx, OFFSET newline
    call print_str
    mov al, input_buf+1
    xor ah, ah
    mov input_len, ax
    ; Null terminate the string at buffer+2+len
    mov bx, OFFSET input_buf + 2
    add bx, ax
    mov BYTE PTR [bx], 0
    pop dx
    POP cx
    POP bx
    POP ax
    ret
read_input ENDP

convert_upper PROC
    push ax 
    PUSH cx
    PUSH si
    mov si, OFFSET input_buf + 2 ; Start at text
    mov cx, input_len
upl:
    mov al, [si]
    cmp al, 'a'
    jb  upn
    cmp al, 'z'
    ja  upn
    sub al, 20h
    mov [si], al
upn:
    inc si
    loop upl
    pop si
    POP cx
    POP ax
    ret
convert_upper ENDP

check_quit PROC
    push cx 
    PUSH si
    PUSH  di
    mov si, OFFSET input_buf + 2
    mov di, OFFSET quit_cmd
    mov cx, 5
    repe cmpsb
    jne nq
    mov al, 1
    jmp qd
nq: mov al, 0
qd: pop di
POP  si
POP  cx
    ret
check_quit ENDP

find_in_dict PROC
    push bx
    PUSH cx
    PUSH si
    PUSH di
    mov di, OFFSET dictionary
dl:
    cmp BYTE PTR [di], 0
    je  dnf
    mov si, OFFSET input_buf + 2 ; Start at text
    push di
cl:
    mov al, [si]
    mov bl, [di]
    cmp al, 0
    je  ce
    cmp al, bl
    jne dn
    inc si
    inc di
    jmp cl
ce:
    cmp bl, 0
    je  df
dn:
    pop di
adv:
    cmp BYTE PTR [di], 0
    je  advd
    inc di
    jmp adv
advd:
    inc di
    jmp dl
df:
    pop di
    mov al, 1
    jmp de
dnf:
    mov al, 0
de:
    pop di
    POP si
    POP cx
    POP bx
    ret
find_in_dict ENDP

check_in_grid PROC
    push bx
    PUSH cx
    PUSH si
    PUSH di
    mov si, OFFSET grid_actual
    mov cx, 256
gs:
    push si
    push cx
    mov di, OFFSET input_buf + 2 ; Start at text
    mov bx, input_len
gm:
    mov al, [si]
    cmp al, [di]
    jne gnm
    inc si
    inc di
    dec bx
    jnz gm
    pop cx
    pop si
    mov al, 1
    jmp ge
gnm:
    pop cx
    pop si
    inc si
    loop gs
    mov al, 0
ge:
    pop di
    POP si
    POP cx
    POP bx
    ret
check_in_grid ENDP

check_duplicate PROC
    push bx
    PUSH cx
    PUSH si
    PUSH di
    mov cx, words_count
    cmp cx, 0
    je  nd
    mov si, OFFSET player_words
dupl:
    push si
    push cx
    mov di, OFFSET input_buf + 2 ; Start at text
dc:
    mov al, [si]
    mov bl, [di]
    cmp al, bl
    jne dn2
    cmp al, 0
    je  isd
    inc si
    inc di
    jmp dc
dn2:
    pop cx
    pop si
    add si, 25
    loop dupl
nd:
    mov al, 0
    jmp de2
isd:
    pop cx
    pop si
    mov al, 1
de2:
    pop di
    POP si
    POP cx
    POP bx
    ret
check_duplicate ENDP

calc_score PROC
    mov ax, input_len
    cmp ax, 3
    je  s3
    cmp ax, 4
    je  s4
    cmp ax, 5
    je  s5
    cmp ax, 6
    je  s6
    shl ax, 1
    ret
s3: mov ax, 3
    ret
s4: mov ax, 5
    ret
s5: mov ax, 7
    ret
s6: mov ax, 10
    ret
calc_score ENDP

save_word PROC
    push ax
    PUSH bx
    PUSH cx
    PUSH si
    PUSH di
    mov ax, words_count
    mov bx, 25
    mul bx
    mov di, OFFSET player_words
    add di, ax
    mov si, OFFSET input_buf + 2 ; Start at text
    mov cx, input_len
    rep movsb
    mov BYTE PTR [di], 0
    pop di
    POP si
    POP cx
    POP bx
    POP ax
    ret
save_word ENDP

show_words PROC
    push ax
    PUSH cx
    PUSH dx
    PUSH si
    mov cx, words_count
    cmp cx, 0
    je  swd
    mov si, OFFSET player_words
swl:
    mov dx, si
    call print_str
    mov dx, OFFSET newline
    call print_str
    add si, 25
    loop swl
swd:
    pop si 
    POP dx
    POP cx
    POP ax
    ret
show_words ENDP

rand_range PROC
    push bx
    PUSH dx
    mov bx, ax
    mov ax, rand_seed
    mov dx, 6FD5h
    mul dx
    add ax, 0B11h
    mov rand_seed, ax
    xor dx, dx
    div bx
    mov ax, dx
    pop dx
    POP bx
    ret
rand_range ENDP

print_str PROC
    push ax
    mov ah, 09h
    int 21h
    pop ax
    ret
print_str ENDP

print_char PROC
    push ax
    PUSH dx
    mov dl, al
    mov ah, 02h
    int 21h
    pop dx 
    POP ax
    ret
print_char ENDP

print_dec PROC
    push ax
    PUSH bx
    PUSH  cx 
    PUSH dx
    mov cx, 0
    mov bx, 10
pds:
    xor dx, dx
    div bx
    push dx
    inc cx
    cmp ax, 0
    jne pds
pdp:
    pop dx
    add dl, '0'
    mov ah, 02h
    int 21h
    loop pdp
    pop dx 
    POP cx
    POP bx
    POP ax
    ret
print_dec ENDP

END main




