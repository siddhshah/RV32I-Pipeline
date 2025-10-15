.section .data
value: .word 0x12FF80AB      # bytes: AB 80 FF 12
value2: .word 0x66543986
dst:   .word 0x00000000

.section .text
.globl _start
_start:
    lui   x5, %hi(value)
    addi  x5, x5, %lo(value)

    lh    x6, 2(x5)      # x6 <- 0x000000AB (from low byte)

    #lui   x7, %hi(dst)
    #addi  x7, x7, %lo(dst)

    lw    x4, 4(x5)      # [dst+0] <- 0xAB
    add x3, x4, x7

    #addi x1, x0, 4
    #addi x3, x1, 8

    slti  x0, x0, -256