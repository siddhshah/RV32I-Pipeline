.section .data
value: .word 0x12FF80AB      # bytes: AB 80 FF 12
value2: .word 0x66543986
dst:   .word 0x00000000

.section .text
.globl _start
_start:
    lui   x5, %hi(value)
    nop
    nop
    nop
    nop
    nop
    addi  x5, x5, %lo(value)
    nop
    nop
    nop
    nop
    nop

    lh    x6, 2(x5)      # x6 <- 0x000000AB (from low byte)
    nop
    nop
    nop
    nop
    nop

    #lui   x7, %hi(dst)
    nop
    nop
    nop
    nop
    nop
    #addi  x7, x7, %lo(dst)
    nop
    nop
    nop
    nop
    nop

    lw    x4, 4(x5)      # [dst+0] <- 0xAB
    nop
    nop
    nop
    nop
    nop

    slti  x0, x0, -256
    nop
    nop
    nop
    nop
    nop